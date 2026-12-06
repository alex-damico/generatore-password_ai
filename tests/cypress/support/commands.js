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
 * Finds a Flutter Web text input field by its Italian label, matching both populated
 * state (aria-label="Label") and empty state where Flutter appends the hint text
 * (aria-label="Label\nHint").
 * @param {string} label - e.g. "Lunghezza", "Numero di Parole", "Separatore"
 */
Cypress.Commands.add('getInputField', (label) => {
  return cy.get('flt-semantics-host input', { timeout: 10000 }).filter((_, el) => {
    const ariaLabel = el.getAttribute('aria-label') || '';
    return ariaLabel === label || ariaLabel.startsWith(`${label}\n`);
  }).first();
});

/**
 * Sets a text input field identified by its Italian aria-label.
 * Handles empty strings safely (e.g. empty passphrase separator) and preserves
 * the element reference across focus/clear when Flutter updates aria-label.
 * @param {string} label - e.g. "Lunghezza", "Numero di Parole", "Separatore"
 * @param {number|string} value
 */
Cypress.Commands.add('setInputField', (label, value) => {
  const stringValue = String(value);

  cy.getInputField(label)
    .should('exist')
    .then(($input) => {
      cy.wrap($input)
        .click({ force: true })
        .clear({ force: true });

      if (stringValue.length > 0) {
        cy.wrap($input).type(stringValue, {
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
  cy.get(`flt-semantics[role="checkbox"][aria-label="${label}"]`, { timeout: 10000 }).then(($checkbox) => {
    const isCurrentlyChecked = $checkbox.attr('aria-checked') === 'true';
    if (isCurrentlyChecked !== targetState) {
      cy.wrap($checkbox).click({ force: true });
    }
  });
  cy.get(`flt-semantics[role="checkbox"][aria-label="${label}"]`)
    .should('have.attr', 'aria-checked', expectedCheckedAttr);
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
 * Asserts that an error message is visible in the UI semantics tree.
 * @param {string} expectedError
 */
Cypress.Commands.add('assertErrorVisible', (expectedError) => {
  cy.get('flt-semantics-host', { timeout: 10000 }).should(($host) => {
    const matchesAriaLabel = Array.from($host.find('[aria-label]')).some(
      (el) => (el.getAttribute('aria-label') || '').includes(expectedError)
    );
    const matchesTextContent = $host.text().includes(expectedError);
    expect(
      matchesAriaLabel || matchesTextContent,
      `expected error "${expectedError}" to be visible in UI`
    ).to.be.true;
  });
});

/**
 * Asserts that an error message is no longer present in the UI semantics tree.
 * @param {string} errorMessage
 */
Cypress.Commands.add('assertErrorNotPresent', (errorMessage) => {
  cy.get('flt-semantics-host', { timeout: 10000 }).should(($host) => {
    const matchesAriaLabel = Array.from($host.find('[aria-label]')).some(
      (el) => (el.getAttribute('aria-label') || '').includes(errorMessage)
    );
    const matchesTextContent = $host.text().includes(errorMessage);
    expect(
      matchesAriaLabel || matchesTextContent,
      `expected error "${errorMessage}" not to be present in UI`
    ).to.be.false;
  });
});
