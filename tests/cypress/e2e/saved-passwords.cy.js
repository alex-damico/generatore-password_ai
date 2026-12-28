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

  const interceptSavedPasswordsSearch = (expectedSearch, alias) => {
    cy.intercept('GET', /\/saved-passwords\?/, (req) => {
      const searchParam = new URL(req.url).searchParams.get('search');
      if (searchParam === expectedSearch) {
        req.alias = alias;
      }
    });
  };

  const saveServiceViaUi = (serviceName, username, onSaved) => {
    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then((genInterception) => {
      expect(genInterception.response.statusCode).to.equal(200);
      cy.setServiceName(serviceName);
      cy.setUsername(username);
      cy.clickSavePassword();

      cy.wait('@savePasswordRequest').then((saveInterception) => {
        expect(saveInterception.response.statusCode).to.equal(201);
        if (onSaved) {
          onSaved(saveInterception.response.body);
        }
      });
    });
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
    cy.intercept('GET', /\/saved-passwords$/).as('getSavedPasswordsRequest');
    cy.intercept('GET', /\/saved-passwords\/\d+$/).as('getSavedPasswordDetailRequest');
    cy.intercept('POST', '**/saved-passwords').as('savePasswordRequest');
    cy.intercept('PUT', /\/saved-passwords\/\d+$/).as('updateSavedPasswordRequest');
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
      cy.assertUiTextVisible('Modifica');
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

  it('filters saved services by service name and username (case-insensitive partial match), opens detail, and resets with "Pulisci ricerca"', () => {
    let githubSaved;
    let gitlabSaved;

    // 1. Save two distinct services through the UI
    saveServiceViaUi('GitHub', 'mario.rossi', (created) => {
      githubSaved = created;
    });
    saveServiceViaUi('GitLab', 'anna.bianchi', (created) => {
      gitlabSaved = created;
    });

    // 2. Navigate to "Servizi Salvati" and verify clear action is hidden while search is empty
    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.have.length(2);
    });

    cy.getInputField('Cerca servizio').should('exist');
    cy.assertUiTextNotPresent('Pulisci ricerca');
    cy.assertUiTextVisible('GitHub');
    cy.assertUiTextVisible('GitLab');

    // 3. Search by partial case-insensitive service name ("HUB" -> matches "GitHub" only)
    interceptSavedPasswordsSearch('HUB', 'searchByServiceRequest');
    cy.setSearchQuery('HUB');

    cy.wait('@searchByServiceRequest').then((interception) => {
      expect(new URL(interception.request.url).searchParams.get('search')).to.equal('HUB');
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.have.length(1);
      expect(interception.response.body[0].id).to.equal(githubSaved.id);
      expect(interception.response.body[0].serviceName).to.equal('GitHub');
    });

    cy.assertUiTextVisible('Pulisci ricerca');
    cy.assertUiTextVisible('GitHub');
    cy.assertUiTextVisible('mario.rossi');
    cy.assertUiTextNotPresent('GitLab');
    cy.assertUiTextNotPresent('anna.bianchi');

    // 4. Search by partial case-insensitive username ("BIANCHI" -> matches "GitLab" / "anna.bianchi")
    interceptSavedPasswordsSearch('BIANCHI', 'searchByUsernameRequest');
    cy.setSearchQuery('BIANCHI');

    cy.wait('@searchByUsernameRequest').then((interception) => {
      expect(new URL(interception.request.url).searchParams.get('search')).to.equal('BIANCHI');
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.have.length(1);
      expect(interception.response.body[0].id).to.equal(gitlabSaved.id);
      expect(interception.response.body[0].username).to.equal('anna.bianchi');
    });

    cy.assertUiTextVisible('Pulisci ricerca');
    cy.assertUiTextVisible('GitLab');
    cy.assertUiTextVisible('anna.bianchi');
    cy.assertUiTextNotPresent('GitHub');
    cy.assertUiTextNotPresent('mario.rossi');

    // 5. Open filtered service detail via GET /saved-passwords/{id}
    cy.clickSavedService('GitLab', 'anna.bianchi');
    cy.wait('@getSavedPasswordDetailRequest').then((detailInterception) => {
      expect(detailInterception.request.url).to.match(
        new RegExp(`/saved-passwords/${gitlabSaved.id}$`)
      );
      expect(detailInterception.response.statusCode).to.equal(200);
      expect(detailInterception.response.body).to.deep.equal(gitlabSaved);

      cy.assertUiTextVisible('Nome Servizio');
      cy.assertUiTextVisible('Username');
      cy.assertUiTextVisible('Password');
      cy.assertUiTextVisible('Creata il');
      cy.assertUiTextVisible(maskedPasswordPlaceholder);
      cy.assertUiTextNotPresent(gitlabSaved.password);

      cy.clickButtonByExactLabel('Mostra password');
      cy.assertUiTextVisible(gitlabSaved.password);
    });

    // 6. Click "Pulisci ricerca" and verify unfiltered GET /saved-passwords restores all services
    cy.intercept('GET', /\/saved-passwords$/).as('clearSearchRequest');
    cy.clickClearSearch();

    cy.wait('@clearSearchRequest').then((clearInterception) => {
      expect(new URL(clearInterception.request.url).search).to.equal('');
      expect(clearInterception.response.statusCode).to.equal(200);
      expect(clearInterception.response.body).to.have.length(2);
    });

    cy.assertUiTextNotPresent('Pulisci ricerca');
    cy.assertUiTextVisible('GitHub');
    cy.assertUiTextVisible('mario.rossi');
    cy.assertUiTextVisible('GitLab');
    cy.assertUiTextVisible('anna.bianchi');
  });

  it('shows "Nessun risultato trovato" for unmatched queries and properly escapes SQL LIKE wildcards (% and _)', () => {
    // 1. Save two services whose names and usernames do not contain SQL LIKE wildcards
    saveServiceViaUi('GitHub', 'mario.rossi');
    saveServiceViaUi('Stripe', 'billing@example.com');

    // 2. Navigate to "Servizi Salvati"
    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.have.length(2);
    });

    // 3. Search for a non-existent query and verify filtered empty state
    interceptSavedPasswordsSearch('ServizioInesistente999', 'searchNoResultsRequest');
    cy.setSearchQuery('ServizioInesistente999');

    cy.wait('@searchNoResultsRequest').then((interception) => {
      expect(new URL(interception.request.url).searchParams.get('search')).to.equal(
        'ServizioInesistente999'
      );
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.deep.equal([]);
    });

    cy.assertUiTextVisible('Nessun risultato trovato');
    cy.assertUiTextNotPresent('Nessun servizio salvato');
    cy.assertUiTextVisible('Pulisci ricerca');
    cy.assertUiTextNotPresent('GitHub');
    cy.assertUiTextNotPresent('Stripe');

    // 4. Search "%" to verify SQL LIKE wildcard escaping does not match all rows
    interceptSavedPasswordsSearch('%', 'searchPercentWildcardRequest');
    cy.setSearchQuery('%');

    cy.wait('@searchPercentWildcardRequest').then((interception) => {
      expect(new URL(interception.request.url).searchParams.get('search')).to.equal('%');
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.deep.equal([]);
    });

    cy.assertUiTextVisible('Nessun risultato trovato');
    cy.assertUiTextNotPresent('Nessun servizio salvato');
    cy.assertUiTextNotPresent('GitHub');
    cy.assertUiTextNotPresent('Stripe');

    // 5. Search "_" to verify single-character SQL LIKE wildcard is also escaped
    interceptSavedPasswordsSearch('_', 'searchUnderscoreWildcardRequest');
    cy.setSearchQuery('_');

    cy.wait('@searchUnderscoreWildcardRequest').then((interception) => {
      expect(new URL(interception.request.url).searchParams.get('search')).to.equal('_');
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.deep.equal([]);
    });

    cy.assertUiTextVisible('Nessun risultato trovato');
    cy.assertUiTextNotPresent('Nessun servizio salvato');
    cy.assertUiTextNotPresent('GitHub');
    cy.assertUiTextNotPresent('Stripe');

    // 6. Reset search and confirm saved services reappear
    cy.intercept('GET', /\/saved-passwords$/).as('clearWildcardSearchRequest');
    cy.clickClearSearch();

    cy.wait('@clearWildcardSearchRequest').then((clearInterception) => {
      expect(new URL(clearInterception.request.url).search).to.equal('');
      expect(clearInterception.response.statusCode).to.equal(200);
      expect(clearInterception.response.body).to.have.length(2);
    });

    cy.assertUiTextNotPresent('Nessun risultato trovato');
    cy.assertUiTextNotPresent('Pulisci ricerca');
    cy.assertUiTextVisible('GitHub');
    cy.assertUiTextVisible('Stripe');
  });

  it('displays backend 400 validation error when search exceeds 100 characters and recovers on "Pulisci ricerca"', () => {
    const oversizedSearch = 'A'.repeat(101);
    const expectedBackendError = 'Search query must not exceed 100 characters.';

    // 1. Save a service and navigate to "Servizi Salvati"
    saveServiceViaUi('GitHub', 'mario.rossi');

    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(200);
      expect(interception.response.body).to.have.length(1);
    });

    // 2. Enter a 101-character search query and verify 400 Bad Request banner in UI
    interceptSavedPasswordsSearch(oversizedSearch, 'oversizedSearchRequest');
    cy.setSearchQuery(oversizedSearch);

    cy.wait('@oversizedSearchRequest').then((interception) => {
      expect(new URL(interception.request.url).searchParams.get('search')).to.equal(
        oversizedSearch
      );
      expect(interception.response.statusCode).to.equal(400);
      expect(interception.response.body.error).to.equal(expectedBackendError);
    });

    cy.assertErrorVisible(expectedBackendError);
    cy.assertUiTextVisible('Pulisci ricerca');

    // 3. Click "Pulisci ricerca" and confirm error clears and list is restored
    cy.intercept('GET', /\/saved-passwords$/).as('recoverSearchRequest');
    cy.clickClearSearch();

    cy.wait('@recoverSearchRequest').then((clearInterception) => {
      expect(new URL(clearInterception.request.url).search).to.equal('');
      expect(clearInterception.response.statusCode).to.equal(200);
      expect(clearInterception.response.body).to.have.length(1);
      expect(clearInterception.response.body[0].serviceName).to.equal('GitHub');
    });

    cy.assertErrorNotPresent(expectedBackendError);
    cy.assertUiTextNotPresent('Pulisci ricerca');
    cy.assertUiTextVisible('GitHub');
    cy.assertUiTextVisible('mario.rossi');
  });

  it('validates required fields, cancels edits without persisting, and updates a saved service via "Modifica" with SQLite MCP verification', () => {
    const missingEditFieldsError = 'Inserisci nome servizio, username e password';
    const updatedServiceName = 'Bitbucket Cloud';
    const updatedUsername = 'luigi.verdi';
    const updatedPassword = 'Updated#Pass2026!';
    let originalSaved;

    // 1. Save a service through the Generator UI and open its detail view in "Servizi Salvati"
    saveServiceViaUi('GitHub', 'mario.rossi', (created) => {
      originalSaved = created;
    });

    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').then((listInterception) => {
      expect(listInterception.response.statusCode).to.equal(200);
      expect(listInterception.response.body).to.have.length(1);
    });

    cy.clickSavedService('GitHub', 'mario.rossi');
    cy.wait('@getSavedPasswordDetailRequest').then((detailInterception) => {
      expect(detailInterception.request.url).to.match(
        new RegExp(`/saved-passwords/${originalSaved.id}$`)
      );
      expect(detailInterception.response.statusCode).to.equal(200);

      // 2. Verify "Modifica" action button is visible alongside all other detail actions
      cy.assertUiTextVisible('Mostra password');
      cy.assertUiTextVisible('Copia');
      cy.assertUiTextVisible('Modifica');
      cy.assertUiTextVisible('Elimina');

      // 3. Enter edit mode and verify all three fields are pre-filled with current service values
      cy.clickButtonByExactLabel('Modifica');
      cy.assertUiTextVisible('Salva modifiche');
      cy.assertUiTextVisible('Annulla');

      cy.assertInputFieldValue('Nome Servizio', originalSaved.serviceName);
      cy.assertInputFieldValue('Username', originalSaved.username);
      cy.assertInputFieldValue('Password', originalSaved.password);

      // 4. Test client-side validation when clearing required fields
      cy.setServiceName('');
      cy.clickButtonByExactLabel('Salva modifiche');
      cy.assertErrorVisible(missingEditFieldsError);

      cy.setServiceName(originalSaved.serviceName);
      cy.assertErrorNotPresent(missingEditFieldsError);

      cy.setUsername('');
      cy.clickButtonByExactLabel('Salva modifiche');
      cy.assertErrorVisible(missingEditFieldsError);

      cy.setUsername(originalSaved.username);
      cy.assertErrorNotPresent(missingEditFieldsError);

      cy.setEditPassword('');
      cy.clickButtonByExactLabel('Salva modifiche');
      cy.assertErrorVisible(missingEditFieldsError);

      // Verify no update was persisted to SQLite while validation failed
      cy.mcpReadQuery(
        `SELECT id, service_name, username, password, created_at FROM saved_passwords WHERE id = ${Number(
          originalSaved.id
        )};`
      ).then((dbResult) => {
        expect(dbResult.rowCount).to.equal(1);
        expect(dbResult.rows[0]).to.deep.equal({
          id: originalSaved.id,
          service_name: originalSaved.serviceName,
          username: originalSaved.username,
          password: originalSaved.password,
          created_at: originalSaved.createdAt,
        });
      });

      // 5. Modify fields and click "Annulla" to verify edit form closes without changing data
      cy.setServiceName('Draft Service');
      cy.setUsername('draft.user');
      cy.setEditPassword('DraftPass!99');
      cy.assertErrorNotPresent(missingEditFieldsError);

      cy.clickButtonByExactLabel('Annulla');

      cy.assertUiTextNotPresent('Salva modifiche');
      cy.assertUiTextNotPresent('Annulla');
      cy.assertUiTextVisible('Modifica');
      cy.assertUiTextVisible(originalSaved.serviceName);
      cy.assertUiTextVisible(originalSaved.username);
      cy.assertUiTextNotPresent('Draft Service');
      cy.assertUiTextNotPresent('draft.user');

      cy.clickButtonByExactLabel('Mostra password');
      cy.assertUiTextVisible(originalSaved.password);
      cy.assertUiTextNotPresent('DraftPass!99');
      cy.clickButtonByExactLabel('Nascondi password');

      // 6. Re-open "Modifica", confirm original values are restored, and save updated values
      cy.clickButtonByExactLabel('Modifica');
      cy.assertInputFieldValue('Nome Servizio', originalSaved.serviceName);
      cy.assertInputFieldValue('Username', originalSaved.username);
      cy.assertInputFieldValue('Password', originalSaved.password);

      // Include outer whitespace on service name and username to verify trimming on PUT
      cy.setServiceName(`  ${updatedServiceName}  `);
      cy.setUsername(`  ${updatedUsername}  `);
      cy.setEditPassword(updatedPassword);
      cy.clickButtonByExactLabel('Salva modifiche');

      cy.wait('@updateSavedPasswordRequest').then((updateInterception) => {
        expect(updateInterception.request.url).to.match(
          new RegExp(`/saved-passwords/${originalSaved.id}$`)
        );

        const requestPayload = parseRequestBody(updateInterception.request.body);
        expect(requestPayload).to.deep.equal({
          serviceName: updatedServiceName,
          username: updatedUsername,
          password: updatedPassword,
        });

        expect(updateInterception.response.statusCode).to.equal(200);
        expect(updateInterception.response.body).to.deep.equal({
          id: originalSaved.id,
          serviceName: updatedServiceName,
          username: updatedUsername,
          password: updatedPassword,
          createdAt: originalSaved.createdAt,
        });

        // 7. Verify SnackBar confirmation and updated detail view in UI
        cy.assertUiTextVisible('Servizio aggiornato');
        cy.assertUiTextNotPresent('Salva modifiche');
        cy.assertUiTextNotPresent('Annulla');
        cy.assertUiTextVisible(updatedServiceName);
        cy.assertUiTextVisible(updatedUsername);
        cy.assertUiTextNotPresent(originalSaved.serviceName);
        cy.assertUiTextNotPresent(originalSaved.username);
        cy.assertUiTextVisible(formatExpectedLocalDate(originalSaved.createdAt));

        // Password remains masked until "Mostra password" is clicked
        cy.assertUiTextVisible(maskedPasswordPlaceholder);
        cy.assertUiTextNotPresent(updatedPassword);
        cy.clickButtonByExactLabel('Mostra password');
        cy.assertUiTextVisible(updatedPassword);
        cy.assertUiTextNotPresent(originalSaved.password);

        // 8. Verify updated row and preserved created_at in SQLite via sqlite-db MCP
        cy.mcpReadQuery(
          `SELECT id, service_name, username, password, created_at FROM saved_passwords WHERE id = ${Number(
            originalSaved.id
          )};`
        ).then((dbResult) => {
          expect(dbResult.rowCount).to.equal(1);
          expect(dbResult.rows[0]).to.deep.equal({
            id: originalSaved.id,
            service_name: updatedServiceName,
            username: updatedUsername,
            password: updatedPassword,
            created_at: originalSaved.createdAt,
          });
        });
      });
    });
  });

  it('displays backend 400 validation and 404 not-found errors during "Modifica" without corrupting SQLite', () => {
    const oversizedServiceName = 'S'.repeat(101);
    const expectedValidationError = 'Service name must not exceed 100 characters.';
    let originalSaved;

    // 1. Save a service through the Generator UI and open edit mode in "Servizi Salvati"
    saveServiceViaUi('GitHub', 'mario.rossi', (created) => {
      originalSaved = created;
    });

    cy.navigateTo('Servizi Salvati');
    cy.wait('@getSavedPasswordsRequest').its('response.statusCode').should('equal', 200);

    cy.clickSavedService('GitHub', 'mario.rossi');
    cy.wait('@getSavedPasswordDetailRequest').then((detailInterception) => {
      expect(detailInterception.response.statusCode).to.equal(200);

      cy.clickButtonByExactLabel('Modifica');
      cy.assertInputFieldValue('Nome Servizio', originalSaved.serviceName);

      // 2. Submit an oversized service name (> 100 chars) to trigger backend 400 Bad Request
      cy.setServiceName(oversizedServiceName);
      cy.clickButtonByExactLabel('Salva modifiche');

      cy.wait('@updateSavedPasswordRequest').then((badRequestInterception) => {
        expect(badRequestInterception.request.url).to.match(
          new RegExp(`/saved-passwords/${originalSaved.id}$`)
        );
        expect(badRequestInterception.response.statusCode).to.equal(400);
        expect(badRequestInterception.response.body.error).to.equal(expectedValidationError);
      });

      cy.assertErrorVisible(expectedValidationError);
      cy.assertUiTextVisible('Salva modifiche');

      // Verify original row in SQLite remains untouched
      cy.mcpReadQuery(
        `SELECT service_name, username, password, created_at FROM saved_passwords WHERE id = ${Number(
          originalSaved.id
        )};`
      ).then((dbResult) => {
        expect(dbResult.rowCount).to.equal(1);
        expect(dbResult.rows[0]).to.deep.equal({
          service_name: originalSaved.serviceName,
          username: originalSaved.username,
          password: originalSaved.password,
          created_at: originalSaved.createdAt,
        });
      });

      // 3. Fix input, remove the record in SQLite, and submit to verify 404 Not Found error in UI
      const expectedNotFoundError = `Saved password with id ${originalSaved.id} was not found.`;

      cy.setServiceName('GitHub Updated');
      cy.assertErrorNotPresent(expectedValidationError);

      cy.mcpWriteQuery(`DELETE FROM saved_passwords WHERE id = ${Number(originalSaved.id)};`);
      cy.clickButtonByExactLabel('Salva modifiche');

      cy.wait('@updateSavedPasswordRequest').then((notFoundInterception) => {
        expect(notFoundInterception.request.url).to.match(
          new RegExp(`/saved-passwords/${originalSaved.id}$`)
        );
        expect(notFoundInterception.response.statusCode).to.equal(404);
        expect(notFoundInterception.response.body.error).to.equal(expectedNotFoundError);
      });

      cy.assertErrorVisible(expectedNotFoundError);
      cy.assertUiTextVisible('Salva modifiche');

      // Confirm no spurious row was inserted
      cy.mcpReadQuery('SELECT COUNT(*) AS total FROM saved_passwords;').then((countResult) => {
        expect(countResult.rows[0].total).to.equal(0);
      });
    });
  });
});
