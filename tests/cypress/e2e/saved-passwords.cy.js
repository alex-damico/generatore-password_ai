describe('Saved Passwords UI E2E and SQLite MCP Verification Tests', () => {
  const isoUtcPattern = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/;
  const maskedPasswordPlaceholder = '••••••••••••';

  const parseRequestBody = (body) => (typeof body === 'string' ? JSON.parse(body) : body);

  const escapeSqlLiteral = (value) => `'${String(value).replace(/'/g, "''")}'`;

  const formatExpectedLocalDate = (isoTimestamp) => {
    const date = new Date(isoTimestamp);
    const pad = (num) => String(num).padStart(2, '0');
    return `${pad(date.getDate())}/${pad(date.getMonth() + 1)}/${date.getFullYear()} ${pad(
      date.getHours()
    )}:${pad(date.getMinutes())}`;
  };

  let originalRowsSnapshot = [];

  const visitAppWithClipboardStub = () => {
    cy.visit('/', {
      onBeforeLoad(win) {
        if (!win.navigator.clipboard) {
          win.navigator.clipboard = {};
        }
        cy.stub(win.navigator.clipboard, 'writeText').as('writeClipboardText').resolves();
      },
    });
    cy.enableFlutterAccessibility();
  };

  before(() => {
    // Snapshot any pre-existing records via sqlite-db MCP so user data is restored after tests
    cy.mcpReadQuery(
      'SELECT id, service_name, username, password, created_at FROM saved_passwords ORDER BY id ASC;'
    ).then((result) => {
      originalRowsSnapshot = result.rows || [];
    });
  });

  after(() => {
    // Clean test records and restore any pre-existing records via sqlite-db MCP
    cy.mcpWriteQuery('DELETE FROM saved_passwords;').then(() => {
      originalRowsSnapshot.forEach((row) => {
        cy.mcpWriteQuery(
          `INSERT INTO saved_passwords (id, service_name, username, password, created_at) VALUES (${Number(
            row.id
          )}, ${escapeSqlLiteral(row.service_name)}, ${escapeSqlLiteral(
            row.username
          )}, ${escapeSqlLiteral(row.password)}, ${escapeSqlLiteral(row.created_at)});`
        );
      });
    });
  });

  beforeEach(() => {
    // Start each test with an empty saved_passwords table via MCP
    cy.mcpWriteQuery('DELETE FROM saved_passwords;');

    // Intercept backend API requests triggered by the frontend
    cy.intercept('POST', '**/genera-password').as('generatePasswordRequest');
    cy.intercept('GET', '**/saved-passwords').as('getSavedPasswordsRequest');
    cy.intercept('GET', '**/saved-passwords/*').as('getSavedPasswordDetailRequest');
    cy.intercept('POST', '**/saved-passwords').as('savePasswordRequest');
    cy.intercept('DELETE', '**/saved-passwords/*').as('deleteSavedPasswordRequest');

    visitAppWithClipboardStub();
  });

  it('verifies sqlite-db MCP server tools, saved_passwords schema, and empty state in "Servizi Salvati"', () => {
    // 1. Verify MCP server exposes expected tools
    cy.mcpListTools().then((tools) => {
      const toolNames = tools.map((tool) => tool.name);
      expect(toolNames).to.include.members([
        'list_tables',
        'describe_table',
        'read_query',
        'write_query',
      ]);
    });

    // 2. Verify saved_passwords table exists and matches AGENTS.md schema
    cy.mcpListTables().then((result) => {
      expect(result.exists).to.be.true;
      expect(result.tables).to.include('saved_passwords');
    });

    cy.mcpDescribeTable('saved_passwords').then((schema) => {
      expect(schema.tableName).to.equal('saved_passwords');
      const columnsByName = Object.fromEntries(schema.columns.map((col) => [col.name, col]));

      expect(Object.keys(columnsByName)).to.deep.equal([
        'id',
        'service_name',
        'username',
        'password',
        'created_at',
      ]);
      expect(columnsByName.id.type).to.equal('INTEGER');
      expect(columnsByName.id.pk).to.equal(1);
      expect(columnsByName.service_name.type).to.equal('TEXT');
      expect(columnsByName.service_name.notnull).to.equal(1);
      expect(columnsByName.username.type).to.equal('TEXT');
      expect(columnsByName.username.notnull).to.equal(1);
      expect(columnsByName.password.type).to.equal('TEXT');
      expect(columnsByName.password.notnull).to.equal(1);
      expect(columnsByName.created_at.type).to.equal('TEXT');
      expect(columnsByName.created_at.notnull).to.equal(1);
    });

    // 3. Navigate to "Servizi Salvati" and verify empty UI state matches empty database
    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.deep.equal([]);
    });

    cy.assertUiTextVisible('Servizi Salvati');
    cy.assertUiTextVisible('Nessun servizio salvato');

    cy.mcpReadQuery('SELECT * FROM saved_passwords;').then((result) => {
      expect(result.rowCount).to.equal(0);
      expect(result.rows).to.deep.equal([]);
    });
  });

  it('shows UI validation errors when saving without required inputs or generated password and writes nothing to SQLite', () => {
    const missingFieldsError = 'Inserisci nome servizio e username';
    const missingPasswordError = 'Genera prima una password da salvare.';

    // 1. Both service name and username empty
    cy.clickSavePassword();
    cy.assertErrorVisible(missingFieldsError);

    // 2. Service name provided, username missing
    cy.setServiceName('GitHub');
    cy.clickSavePassword();
    cy.assertErrorVisible(missingFieldsError);

    // 3. Username provided, service name missing
    cy.setServiceName('');
    cy.setUsername('mario.rossi');
    cy.clickSavePassword();
    cy.assertErrorVisible(missingFieldsError);

    // 4. Both fields provided, but no password has been generated yet
    cy.setServiceName('GitHub');
    cy.clickSavePassword();
    cy.assertErrorVisible(missingPasswordError);

    // 5. Verify via MCP that no rows were persisted in SQLite
    cy.mcpReadQuery('SELECT COUNT(*) AS total FROM saved_passwords;').then((result) => {
      expect(result.rows[0].total).to.equal(0);
    });
  });

  it('generates and saves a password from the UI and verifies the exact row in SQLite via MCP', () => {
    cy.setLength(20);
    cy.toggleCheckbox('Includi Numeri', true);
    cy.toggleCheckbox('Includi Simboli', true);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((genInterception) => {
      expect(genInterception.response.statusCode).to.equal(200);
      const generatedPassword = genInterception.response.body.password;
      expect(generatedPassword).to.have.length(20);
      cy.assertDisplayedPassword(generatedPassword);

      // Enter values with outer whitespace to verify trimming on save
      cy.setServiceName('  GitHub  ');
      cy.setUsername('  mario.rossi  ');
      cy.clickSavePassword();

      cy.wait('@savePasswordRequest').then((saveInterception) => {
        const requestPayload = parseRequestBody(saveInterception.request.body);
        expect(requestPayload).to.deep.equal({
          serviceName: 'GitHub',
          username: 'mario.rossi',
          password: generatedPassword,
        });

        expect(saveInterception.response.statusCode).to.equal(201);
        const created = saveInterception.response.body;
        expect(created.id).to.be.a('number');
        expect(created.serviceName).to.equal('GitHub');
        expect(created.username).to.equal('mario.rossi');
        expect(created.password).to.equal(generatedPassword);
        expect(created.createdAt).to.match(isoUtcPattern);

        // Verify confirmation banner in UI
        cy.assertUiTextVisible('Password salvata');

        // Verify persisted record directly in SQLite through the sqlite-db MCP server
        cy.mcpReadQuery(
          `SELECT id, service_name, username, password, created_at FROM saved_passwords WHERE id = ${Number(
            created.id
          )};`
        ).then((dbResult) => {
          expect(dbResult.rowCount).to.equal(1);
          const dbRow = dbResult.rows[0];
          expect(dbRow.id).to.equal(created.id);
          expect(dbRow.service_name).to.equal('GitHub');
          expect(dbRow.username).to.equal('mario.rossi');
          expect(dbRow.password).to.equal(generatedPassword);
          expect(dbRow.created_at).to.equal(created.createdAt);
        });

        // Verify input fields were cleared after saving: submitting again triggers UI validation
        cy.clickSavePassword();
        cy.assertErrorVisible('Inserisci nome servizio e username');

        cy.mcpReadQuery('SELECT COUNT(*) AS total FROM saved_passwords;').then((countResult) => {
          expect(countResult.rows[0].total).to.equal(1);
        });
      });
    });
  });

  it('generates and saves a passphrase from the UI and verifies the exact passphrase in SQLite via MCP', () => {
    cy.selectMode('Passphrase');
    cy.setWordCount(5);
    cy.setSeparator('_');
    cy.toggleCheckbox('Iniziali Maiuscole', true);
    cy.toggleCheckbox('Includi Numeri', true);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((genInterception) => {
      expect(genInterception.response.statusCode).to.equal(200);
      const generatedPassphrase = genInterception.response.body.password;
      expect(generatedPassphrase.split('_')).to.have.length(5);
      cy.assertDisplayedPassword(generatedPassphrase);

      cy.setServiceName('AWS Console');
      cy.setUsername('cloud.admin');
      cy.clickSavePassword();

      cy.wait('@savePasswordRequest').then((saveInterception) => {
        expect(saveInterception.response.statusCode).to.equal(201);
        const created = saveInterception.response.body;
        expect(created.password).to.equal(generatedPassphrase);

        cy.assertUiTextVisible('Password salvata');

        cy.mcpReadQuery(
          `SELECT id, service_name, username, password, created_at FROM saved_passwords WHERE id = ${Number(
            created.id
          )};`
        ).then((dbResult) => {
          expect(dbResult.rowCount).to.equal(1);
          expect(dbResult.rows[0]).to.deep.equal({
            id: created.id,
            service_name: 'AWS Console',
            username: 'cloud.admin',
            password: generatedPassphrase,
            created_at: created.createdAt,
          });
        });
      });
    });
  });

  it('lists saved services ordered by most recent, opens detail view, toggles password visibility, and copies password', () => {
    let firstSaved;
    let secondSaved;

    // 1. Save first credential (Password mode)
    cy.setLength(18);
    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then((genInterception) => {
      const password = genInterception.response.body.password;
      cy.setServiceName('GitHub');
      cy.setUsername('mario.rossi');
      cy.clickSavePassword();

      cy.wait('@savePasswordRequest').then((saveInterception) => {
        expect(saveInterception.response.statusCode).to.equal(201);
        firstSaved = saveInterception.response.body;
        expect(firstSaved.password).to.equal(password);
      });
    });

    // 2. Save second credential (Passphrase mode)
    cy.selectMode('Passphrase');
    cy.setWordCount(4);
    cy.setSeparator('-');
    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then((genInterception) => {
      const passphrase = genInterception.response.body.password;
      cy.setServiceName('GitLab');
      cy.setUsername('anna.bianchi');
      cy.clickSavePassword();

      cy.wait('@savePasswordRequest').then((saveInterception) => {
        expect(saveInterception.response.statusCode).to.equal(201);
        secondSaved = saveInterception.response.body;
        expect(secondSaved.password).to.equal(passphrase);
      });
    });

    // 3. Navigate to "Servizi Salvati" and verify list ordering matches SQLite (id DESC)
    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').then((listInterception) => {
      expect(listInterception.response.statusCode).to.equal(200);
      const apiItems = listInterception.response.body;
      expect(apiItems).to.have.length(2);
      expect(apiItems[0].id).to.equal(secondSaved.id);
      expect(apiItems[1].id).to.equal(firstSaved.id);

      cy.mcpReadQuery(
        'SELECT id, service_name, username, password, created_at FROM saved_passwords ORDER BY id DESC;'
      ).then((dbResult) => {
        expect(dbResult.rowCount).to.equal(2);
        expect(dbResult.rows[0].service_name).to.equal('GitLab');
        expect(dbResult.rows[1].service_name).to.equal('GitHub');
      });
    });

    cy.assertUiTextVisible('GitLab');
    cy.assertUiTextVisible('anna.bianchi');
    cy.assertUiTextVisible('GitHub');
    cy.assertUiTextVisible('mario.rossi');

    // 4. Open "GitHub" detail via GET /saved-passwords/{id} and verify all detail fields & masked password
    cy.clickSavedService('GitHub', 'mario.rossi');
    cy.wait('@getSavedPasswordDetailRequest').then((detailInterception) => {
      expect(detailInterception.request.url).to.match(
        new RegExp(`/saved-passwords/${firstSaved.id}$`)
      );
      expect(detailInterception.response.statusCode).to.equal(200);
      expect(detailInterception.response.body).to.deep.equal(firstSaved);

      const expectedFormattedDate = formatExpectedLocalDate(firstSaved.createdAt);

      cy.assertUiTextVisible('Nome Servizio');
      cy.assertUiTextVisible('Username');
      cy.assertUiTextVisible('Password');
      cy.assertUiTextVisible('Creata il');
      cy.assertUiTextVisible(expectedFormattedDate);
      cy.assertUiTextVisible(maskedPasswordPlaceholder);
      cy.assertUiTextNotPresent(firstSaved.password);

      cy.assertUiTextVisible('Mostra password');
      cy.assertUiTextVisible('Copia');
      cy.assertUiTextVisible('Elimina');

      // 5. Reveal password via "Mostra password"
      cy.clickButtonByExactLabel('Mostra password');
      cy.assertUiTextVisible(firstSaved.password);
      cy.assertUiTextVisible('Nascondi password');

      // 6. Hide password again via "Nascondi password"
      cy.clickButtonByExactLabel('Nascondi password');
      cy.assertUiTextVisible(maskedPasswordPlaceholder);
      cy.assertUiTextNotPresent(firstSaved.password);
      cy.assertUiTextVisible('Mostra password');

      // 7. Copy password via "Copia" action button
      cy.clickButtonByExactLabel('Copia');
      cy.get('@writeClipboardText')
        .should('have.been.called')
        .its('lastCall.args.0')
        .should('equal', firstSaved.password);
      cy.assertUiTextVisible('Password copiata negli appunti!');

      // 8. Switch selection to "GitLab" and verify detail loads masked by default
      cy.clickSavedService('GitLab', 'anna.bianchi');
      cy.wait('@getSavedPasswordDetailRequest').then((secondDetailInterception) => {
        expect(secondDetailInterception.request.url).to.match(
          new RegExp(`/saved-passwords/${secondSaved.id}$`)
        );
        expect(secondDetailInterception.response.statusCode).to.equal(200);

        cy.assertUiTextVisible(maskedPasswordPlaceholder);
        cy.assertUiTextNotPresent(secondSaved.password);

        cy.clickButtonByExactLabel('Mostra password');
        cy.assertUiTextVisible(secondSaved.password);

        // Collapse the open detail panel by clicking the header row again
        cy.clickSavedService('GitLab', 'anna.bianchi');
        cy.assertUiTextNotPresent('Nascondi password');
        cy.assertUiTextNotPresent(secondSaved.password);
      });
    });

    // 9. Navigate back to "Generatore" and confirm generator form is rendered again
    cy.navigateTo('Generatore');
    cy.assertUiTextVisible('Genera Password');
  });

  it('deletes saved services from the UI and verifies deletion in SQLite via MCP until empty state', () => {
    let stripeSaved;
    let vercelSaved;

    // Create two saved services through the Generator UI
    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then(() => {
      cy.setServiceName('Stripe');
      cy.setUsername('billing@example.com');
      cy.clickSavePassword();
      cy.wait('@savePasswordRequest').then((interception) => {
        stripeSaved = interception.response.body;
      });
    });

    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then(() => {
      cy.setServiceName('Vercel');
      cy.setUsername('deploy@example.com');
      cy.clickSavePassword();
      cy.wait('@savePasswordRequest').then((interception) => {
        vercelSaved = interception.response.body;
      });
    });

    // Navigate to "Servizi Salvati"
    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').its('response.statusCode').should('equal', 200);

    // Delete "Stripe"
    cy.clickSavedService('Stripe', 'billing@example.com');
    cy.wait('@getSavedPasswordDetailRequest').its('response.statusCode').should('equal', 200);
    cy.clickButtonByExactLabel('Elimina');

    cy.wait('@deleteSavedPasswordRequest').then((deleteInterception) => {
      expect(deleteInterception.request.url).to.match(
        new RegExp(`/saved-passwords/${stripeSaved.id}$`)
      );
      expect(deleteInterception.response.statusCode).to.equal(204);

      cy.assertUiTextVisible('Servizio eliminato.');
      cy.assertUiTextNotPresent('Stripe');
      cy.assertUiTextVisible('Vercel');

      // Verify in SQLite via MCP that only Vercel remains
      cy.mcpReadQuery(
        'SELECT id, service_name, username, password FROM saved_passwords ORDER BY id DESC;'
      ).then((dbResult) => {
        expect(dbResult.rowCount).to.equal(1);
        expect(dbResult.rows[0].id).to.equal(vercelSaved.id);
        expect(dbResult.rows[0].service_name).to.equal('Vercel');
      });
    });

    // Delete remaining service ("Vercel") and verify transition to empty state
    cy.clickSavedService('Vercel', 'deploy@example.com');
    cy.wait('@getSavedPasswordDetailRequest').its('response.statusCode').should('equal', 200);
    cy.clickButtonByExactLabel('Elimina');

    cy.wait('@deleteSavedPasswordRequest').then((deleteInterception) => {
      expect(deleteInterception.request.url).to.match(
        new RegExp(`/saved-passwords/${vercelSaved.id}$`)
      );
      expect(deleteInterception.response.statusCode).to.equal(204);

      cy.assertUiTextVisible('Nessun servizio salvato');

      // Verify in SQLite via MCP that table is now completely empty
      cy.mcpReadQuery('SELECT * FROM saved_passwords;').then((dbResult) => {
        expect(dbResult.rowCount).to.equal(0);
      });
    });
  });

  it('retains saved services across a full browser reload and matches SQLite via MCP', () => {
    cy.setLength(22);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((genInterception) => {
      const generatedPassword = genInterception.response.body.password;

      cy.setServiceName('Notion');
      cy.setUsername('team.docs');
      cy.clickSavePassword();

      cy.wait('@savePasswordRequest').then((saveInterception) => {
        expect(saveInterception.response.statusCode).to.equal(201);
        const created = saveInterception.response.body;

        // Perform full page reload
        visitAppWithClipboardStub();

        // Navigate to "Servizi Salvati" and verify persistence in UI and SQLite
        cy.navigateTo('Servizi Salvati');
        cy.wait('@getSavedPasswordsRequest').its('response.statusCode').should('equal', 200);

        cy.clickSavedService('Notion', 'team.docs');
        cy.wait('@getSavedPasswordDetailRequest').its('response.statusCode').should('equal', 200);
        cy.clickButtonByExactLabel('Mostra password');
        cy.assertUiTextVisible(generatedPassword);

        cy.mcpReadQuery(
          `SELECT id, service_name, username, password, created_at FROM saved_passwords WHERE id = ${Number(
            created.id
          )};`
        ).then((dbResult) => {
          expect(dbResult.rowCount).to.equal(1);
          expect(dbResult.rows[0].service_name).to.equal('Notion');
          expect(dbResult.rows[0].username).to.equal('team.docs');
          expect(dbResult.rows[0].password).to.equal(generatedPassword);
        });
      });
    });
  });

  it('displays backend 400 validation error when service name exceeds 100 characters without writing to SQLite', () => {
    const oversizedServiceName = 'S'.repeat(101);
    const expectedBackendError = 'Service name must not exceed 100 characters.';

    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').its('response.statusCode').should('equal', 200);

    cy.setServiceName(oversizedServiceName);
    cy.setUsername('mario.rossi');
    cy.clickSavePassword();

    cy.wait('@savePasswordRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(400);
      expect(interception.response.body.error).to.equal(expectedBackendError);
    });

    cy.assertErrorVisible(expectedBackendError);

    cy.mcpReadQuery('SELECT COUNT(*) AS total FROM saved_passwords;').then((result) => {
      expect(result.rows[0].total).to.equal(0);
    });
  });
});
