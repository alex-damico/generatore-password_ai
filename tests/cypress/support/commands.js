// ***********************************************
// Custom Cypress commands for Flutter Web testing
// ***********************************************

/**
 * Enables accessibility tree in Flutter Web so that semantics nodes
 * (buttons, checkboxes, inputs) are rendered into the DOM.
 */
Cypress.Commands.add('enableFlutterAccessibility', () => {
  // Wait for Flutter Web to mount the accessibility placeholder and click it
  cy.get('flt-semantics-placeholder[role="button"]', { timeout: 15000 })
    .should('exist')
    .click({ force: true });

  // Ensure semantics tree is fully mounted with the input field
  cy.get('input[aria-label="Lunghezza"]', { timeout: 15000 }).should('exist');
});

/**
 * Selects the generator mode ("Password" or "Passphrase") via the UI mode selector
 * and waits for the corresponding mode-specific form fields to mount.
 * @param {'Password'|'Passphrase'} modeLabel
 */
Cypress.Commands.add('selectMode', (modeLabel) => {
  const exactLabelPattern = new RegExp(`^${modeLabel}$`);
  cy.get('flt-semantics[role="radio"], flt-semantics[role="button"]', { timeout: 10000 })
    .filter((_, el) => {
      const text = (el.textContent || '').trim();
      const ariaLabel = (el.getAttribute('aria-label') || '').trim();
      return exactLabelPattern.test(text) || exactLabelPattern.test(ariaLabel);
    })
    .first()
    .should('be.visible')
    .click({ force: true });

  const expectedFieldLabel = modeLabel === 'Passphrase' ? 'Numero di Parole' : 'Lunghezza';
  cy.getInputField(expectedFieldLabel).should('exist');
});

/**
 * Finds a Flutter Web text input or multiline textarea field by its Italian label,
 * matching both populated state (aria-label="Label") and empty state where Flutter
 * appends the hint text (aria-label="Label\nHint").
 * @param {string} label - e.g. "Lunghezza", "Numero di Parole", "Separatore", "Note (opzionale)"
 */
Cypress.Commands.add('getInputField', (label) => {
  return cy
    .get('flt-semantics-host input, flt-semantics-host textarea', { timeout: 10000 })
    .filter((_, el) => {
      const ariaLabel = el.getAttribute('aria-label') || '';
      return ariaLabel === label || ariaLabel.startsWith(`${label}\n`);
    })
    .first();
});

/**
 * Sets a text input or textarea field identified by its Italian aria-label.
 * Handles empty strings safely (e.g. empty passphrase separator or clearing optional notes)
 * and preserves the element reference across focus/clear when Flutter updates aria-label.
 * @param {string} label - e.g. "Lunghezza", "Numero di Parole", "Separatore", "Note (opzionale)"
 * @param {number|string} value
 * @param {{ delay?: number }} [options]
 */
Cypress.Commands.add('setInputField', (label, value, options = {}) => {
  const stringValue = String(value);

  cy.getInputField(label)
    .should('exist')
    .then(($input) => {
      cy.wrap($input).click({ force: true }).clear({ force: true });

      if (stringValue.length > 0) {
        const typeOptions = {
          parseSpecialCharSequences: false,
          force: true,
        };
        if (typeof options.delay === 'number') {
          typeOptions.delay = options.delay;
        }
        cy.wrap($input).type(stringValue, typeOptions);
      }

      cy.wrap($input)
        .trigger('input', { force: true })
        .trigger('change', { force: true })
        .blur({ force: true });
    });
});

/**
 * Sets the length input field ("Lunghezza") with the specified value.
 * @param {number|string} length
 */
Cypress.Commands.add('setLength', (length) => {
  cy.setInputField('Lunghezza', length);
});

/**
 * Sets the word count input field ("Numero di Parole") with the specified value.
 * @param {number|string} wordCount
 */
Cypress.Commands.add('setWordCount', (wordCount) => {
  cy.setInputField('Numero di Parole', wordCount);
});

/**
 * Sets the separator input field ("Separatore") with the specified value.
 * @param {string} separator
 */
Cypress.Commands.add('setSeparator', (separator) => {
  cy.setInputField('Separatore', separator);
});

/**
 * Sets the checkbox state for the given Italian UI label.
 * @param {string} label - e.g. "Includi Numeri", "Includi Simboli", "Iniziali Maiuscole"
 * @param {boolean} targetState - true to check, false to uncheck
 */
Cypress.Commands.add('toggleCheckbox', (label, targetState) => {
  const expectedCheckedAttr = targetState ? 'true' : 'false';
  cy.get(`flt-semantics[role="checkbox"][aria-label="${label}"]`, { timeout: 10000 }).then(
    ($checkbox) => {
      const isCurrentlyChecked = $checkbox.attr('aria-checked') === 'true';
      if (isCurrentlyChecked !== targetState) {
        cy.wrap($checkbox).click({ force: true });
      }
    }
  );
  cy.get(`flt-semantics[role="checkbox"][aria-label="${label}"]`).should(
    'have.attr',
    'aria-checked',
    expectedCheckedAttr
  );
});

/**
 * Clicks the "Genera Password" button.
 */
Cypress.Commands.add('clickGeneratePassword', () => {
  cy.contains('flt-semantics[role="button"]', 'Genera Password', { timeout: 10000 })
    .should('be.visible')
    .click({ force: true });
});

/**
 * Clicks the "Copia password" button.
 */
Cypress.Commands.add('clickCopyPassword', () => {
  cy.contains('flt-semantics[role="button"]', 'Copia password', { timeout: 10000 })
    .should('be.visible')
    .click({ force: true });
});

/**
 * Verifies that the generated password or passphrase is rendered on screen
 * by clicking the "Copia password" button (visible only when a result is displayed)
 * and asserting the live UI value copied to the clipboard matches expectedText.
 * @param {string} expectedText
 */
Cypress.Commands.add('assertDisplayedPassword', (expectedText) => {
  cy.clickCopyPassword();
  cy.get('@writeClipboardText')
    .should('have.been.called')
    .its('lastCall.args.0')
    .should('equal', expectedText);
});

/**
 * Clicks a Flutter Web semantic button matching the exact Italian label.
 * @param {string} label - e.g. "Generatore", "Servizi Salvati", "Salva Password", "Copia", "Elimina"
 */
Cypress.Commands.add('clickButtonByExactLabel', (label) => {
  cy.get('flt-semantics[role="button"]', { timeout: 10000 })
    .filter((_, el) => {
      const text = (el.textContent || '').trim();
      const ariaLabel = (el.getAttribute('aria-label') || '').trim();
      return text === label || ariaLabel === label;
    })
    .first()
    .should('exist')
    .click({ force: true });
});

/**
 * Navigates between top-level application destinations ("Generatore" or "Servizi Salvati").
 * @param {'Generatore'|'Servizi Salvati'} destinationLabel
 */
Cypress.Commands.add('navigateTo', (destinationLabel) => {
  cy.clickButtonByExactLabel(destinationLabel);
});

/**
 * Sets the service name input field ("Nome Servizio").
 * @param {string} serviceName
 */
Cypress.Commands.add('setServiceName', (serviceName) => {
  cy.setInputField('Nome Servizio', serviceName);
});

/**
 * Sets the username input field ("Username").
 * @param {string} username
 */
Cypress.Commands.add('setUsername', (username) => {
  cy.setInputField('Username', username);
});

/**
 * Sets the password input field ("Password") in the saved service edit form.
 * @param {string} password
 */
Cypress.Commands.add('setEditPassword', (password) => {
  cy.setInputField('Password', password);
});

/**
 * Sets the optional notes field ("Note (opzionale)") in either the Generator save form
 * or the Saved Services edit form.
 * @param {string} notes
 */
Cypress.Commands.add('setNotes', (notes) => {
  cy.setInputField('Note (opzionale)', notes, { delay: 0 });
});

/**
 * Focuses a Flutter Web semantic text input or textarea field so Flutter hydrates its DOM value,
 * then asserts that the current value matches expectedValue.
 * @param {string} label - e.g. "Nome Servizio", "Username", "Password", "Note (opzionale)"
 * @param {string|number} expectedValue
 */
Cypress.Commands.add('assertInputFieldValue', (label, expectedValue) => {
  cy.getInputField(label)
    .should('exist')
    .click({ force: true })
    .should('have.value', String(expectedValue));
});

/**
 * Clicks the "Salva Password" button.
 */
Cypress.Commands.add('clickSavePassword', () => {
  cy.clickButtonByExactLabel('Salva Password');
});

/**
 * Sets the saved services search input field ("Cerca servizio") with minimal typing delay
 * so the frontend search debounce fires once with the final query value.
 * @param {string} query
 */
Cypress.Commands.add('setSearchQuery', (query) => {
  const stringValue = String(query);

  cy.getInputField('Cerca servizio')
    .should('exist')
    .then(($input) => {
      cy.wrap($input).click({ force: true }).clear({ force: true });

      if (stringValue.length > 0) {
        cy.wrap($input).type(stringValue, {
          delay: 0,
          parseSpecialCharSequences: false,
          force: true,
        });
      }

      cy.wrap($input)
        .trigger('input', { force: true })
        .trigger('change', { force: true })
        .blur({ force: true });
    });
});

/**
 * Clicks the "Pulisci ricerca" button inside the saved services search field.
 */
Cypress.Commands.add('clickClearSearch', () => {
  cy.clickButtonByExactLabel('Pulisci ricerca');
});

/**
 * Clicks a saved service summary row in the "Servizi Salvati" screen to expand or collapse its detail.
 * Handles both standalone tappable Flutter semantics nodes (2+ saved items) and the single-item
 * case where Flutter Web merges the page header and single InkWell into one `<header>` node.
 * @param {string} serviceName
 * @param {string} [username]
 */
Cypress.Commands.add('clickSavedService', (serviceName, username) => {
  const getCombinedText = (el) => {
    const parts = [el.getAttribute('aria-label') || '', el.textContent || ''];
    el.querySelectorAll('[aria-label]').forEach((child) => {
      parts.push(child.getAttribute('aria-label') || '');
    });
    return parts.join('\n');
  };

  const findMatchingElement = ($host) => {
    const matchesService = (el) => {
      const combined = getCombinedText(el);
      const hasService = combined.includes(serviceName);
      const hasUsername = username ? combined.includes(username) : true;
      return hasService && hasUsername;
    };

    // 1. Prefer Flutter's explicit tappable semantics node (present when 2+ items exist)
    const tappableCandidates = Array.from(
      $host.find('[flt-tappable], [role="button"], button')
    ).filter(matchesService);

    if (tappableCandidates.length > 0) {
      return tappableCandidates[tappableCandidates.length - 1];
    }

    // 2. Handle Flutter Web merging the header and single card into a <header tabindex="0"> node
    const mergedCandidates = Array.from($host.find('[aria-label], [tabindex="0"]')).filter(
      matchesService
    );
    if (mergedCandidates.length > 0) {
      return mergedCandidates[mergedCandidates.length - 1];
    }

    return undefined;
  };

  cy.get('flt-semantics-host', { timeout: 10000 })
    .should(($host) => {
      const match = findMatchingElement($host);
      expect(
        match,
        `expected saved service "${serviceName}" (${username || 'any'}) to be present in UI`
      ).to.exist;
    })
    .then(($host) => {
      const match = findMatchingElement($host);
      if (match.hasAttribute('flt-tappable') || match.getAttribute('role') === 'button') {
        cy.wrap(match).click({ force: true });
        return;
      }

      // When Flutter merges the page header and the single card into one <header> container,
      // the card row sits in the lower portion of the container (above the 24px bottom card padding).
      // Dispatch the click directly onto Flutter's view element so CanvasKit receives the pointer events.
      const rect = match.getBoundingClientRect();
      const targetClientX = rect.left + rect.width / 2;
      const targetClientY = rect.bottom - 58;

      cy.get('flutter-view, flt-glass-pane')
        .first()
        .then(($view) => {
          const viewRect = $view[0].getBoundingClientRect();
          const relX = Math.round(targetClientX - viewRect.left);
          const relY = Math.round(targetClientY - viewRect.top);
          cy.wrap($view).click(relX, relY, { force: true });
        });
    });
});

/**
 * Asserts that a text string is rendered in the Flutter Web semantics tree.
 * @param {string} expectedText
 */
Cypress.Commands.add('assertUiTextVisible', (expectedText) => {
  cy.get('flt-semantics-host', { timeout: 10000 }).should(($host) => {
    const matchesAriaLabel = Array.from($host.find('[aria-label]')).some((el) =>
      (el.getAttribute('aria-label') || '').includes(expectedText)
    );
    const matchesTextContent = $host.text().includes(expectedText);
    expect(matchesAriaLabel || matchesTextContent, `expected "${expectedText}" to be visible in UI`)
      .to.be.true;
  });
});

/**
 * Asserts that a text string is not present in the Flutter Web semantics tree.
 * @param {string} unexpectedText
 */
Cypress.Commands.add('assertUiTextNotPresent', (unexpectedText) => {
  cy.get('flt-semantics-host', { timeout: 10000 }).should(($host) => {
    const matchesAriaLabel = Array.from($host.find('[aria-label]')).some((el) =>
      (el.getAttribute('aria-label') || '').includes(unexpectedText)
    );
    const matchesTextContent = $host.text().includes(unexpectedText);
    expect(
      matchesAriaLabel || matchesTextContent,
      `expected "${unexpectedText}" not to be present in UI`
    ).to.be.false;
  });
});

/**
 * Asserts that an error message is visible in the UI semantics tree.
 * @param {string} expectedError
 */
Cypress.Commands.add('assertErrorVisible', (expectedError) => {
  cy.assertUiTextVisible(expectedError);
});

/**
 * Asserts that an error message is no longer present in the UI semantics tree.
 * @param {string} errorMessage
 */
Cypress.Commands.add('assertErrorNotPresent', (errorMessage) => {
  cy.assertUiTextNotPresent(errorMessage);
});

// ***********************************************
// MCP (sqlite-db) database inspection commands
// ***********************************************

Cypress.Commands.add('mcpListTools', () => cy.task('mcpListTools'));
Cypress.Commands.add('mcpListTables', () => cy.task('mcpListTables'));
Cypress.Commands.add('mcpDescribeTable', (tableName) => cy.task('mcpDescribeTable', tableName));
Cypress.Commands.add('mcpReadQuery', (query) => cy.task('mcpReadQuery', query));
Cypress.Commands.add('mcpWriteQuery', (query) => cy.task('mcpWriteQuery', query));
