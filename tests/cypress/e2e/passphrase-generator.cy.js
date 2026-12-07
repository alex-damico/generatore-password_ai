describe('Passphrase Mode and Mode Switching E2E Tests', () => {
  const lowercaseWordPattern = /^[a-z]+$/;
  const capitalizedWordPattern = /^[A-Z][a-z]+$/;
  const lowercaseWordWithNumberPattern = /^[a-z]+(\d{1,2})$/;
  const capitalizedWordWithNumberPattern = /^[A-Z][a-z]+(\d{1,2})$/;

  const parseRequestBody = (body) => (typeof body === 'string' ? JSON.parse(body) : body);

  beforeEach(() => {
    // Intercept API calls to backend
    cy.intercept('POST', '**/genera-password').as('generatePasswordRequest');

    // Visit frontend application and stub clipboard API
    cy.visit('/', {
      onBeforeLoad(win) {
        if (!win.navigator.clipboard) {
          win.navigator.clipboard = {};
        }
        cy.stub(win.navigator.clipboard, 'writeText').as('writeClipboardText').resolves();
      },
    });

    // Enable Flutter accessibility mode to access the semantics tree in DOM
    cy.enableFlutterAccessibility();

    // Switch to Passphrase mode before each test
    cy.selectMode('Passphrase');
  });

  it('displays default passphrase options and generates a default 4-word hyphen-separated passphrase', () => {
    // Verify copy button is hidden initially and passphrase fields/checkboxes are in their default states
    cy.contains('flt-semantics[role="button"]', 'Copia password').should('not.exist');
    cy.getInputField('Numero di Parole').should('exist');
    cy.getInputField('Separatore').should('exist');
    cy.get('flt-semantics[role="checkbox"][aria-label="Iniziali Maiuscole"]').should(
      'have.attr',
      'aria-checked',
      'false'
    );
    cy.get('flt-semantics[role="checkbox"][aria-label="Includi Numeri"]').should(
      'have.attr',
      'aria-checked',
      'false'
    );

    // Generate passphrase with defaults
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: 4,
        separator: '-',
        capitalize: false,
        number: false,
      });

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      const words = generatedPassphrase.split('-');

      expect(words).to.have.length(4);
      words.forEach((word) => {
        expect(word).to.match(lowercaseWordPattern, 'each word must be lowercase ASCII letters');
      });

      // Verify displayed passphrase on screen via copy button and snackbar feedback
      cy.assertDisplayedPassword(generatedPassphrase);
      cy.contains('flt-semantics', 'Password copiata negli appunti!').should('be.visible');
    });
  });

  it('generates a passphrase with custom word count and custom separator', () => {
    const targetWordCount = 6;
    const targetSeparator = '_';

    cy.setWordCount(targetWordCount);
    cy.setSeparator(targetSeparator);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: targetWordCount,
        separator: targetSeparator,
        capitalize: false,
        number: false,
      });

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      const words = generatedPassphrase.split(targetSeparator);

      expect(words).to.have.length(targetWordCount);
      words.forEach((word) => {
        expect(word).to.match(lowercaseWordPattern);
      });

      cy.assertDisplayedPassword(generatedPassphrase);
    });
  });

  it('supports empty separator and multi-character separator up to 3 characters', () => {
    // 1. Empty separator with capitalized words so exact word count can be verified
    cy.setWordCount(3);
    cy.setSeparator('');
    cy.toggleCheckbox('Iniziali Maiuscole', true);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: 3,
        separator: '',
        capitalize: true,
        number: false,
      });

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      expect(generatedPassphrase).to.match(/^([A-Z][a-z]+){3}$/);
      cy.assertDisplayedPassword(generatedPassphrase);
    });

    // 2. Multi-character separator of length 3 (" - ")
    const multiCharSeparator = ' - ';
    cy.setWordCount(4);
    cy.setSeparator(multiCharSeparator);
    cy.toggleCheckbox('Iniziali Maiuscole', false);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: 4,
        separator: multiCharSeparator,
        capitalize: false,
        number: false,
      });

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      const words = generatedPassphrase.split(multiCharSeparator);

      expect(words).to.have.length(4);
      words.forEach((word) => {
        expect(word).to.match(lowercaseWordPattern);
      });
      cy.assertDisplayedPassword(generatedPassphrase);
    });
  });

  it('capitalizes the first letter of every word when "Iniziali Maiuscole" is checked', () => {
    const targetWordCount = 5;

    cy.setWordCount(targetWordCount);
    cy.setSeparator('.');
    cy.toggleCheckbox('Iniziali Maiuscole', true);
    cy.toggleCheckbox('Includi Numeri', false);

    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: targetWordCount,
        separator: '.',
        capitalize: true,
        number: false,
      });

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      const words = generatedPassphrase.split('.');

      expect(words).to.have.length(targetWordCount);
      words.forEach((word) => {
        expect(word).to.match(
          capitalizedWordPattern,
          'each word must start with an uppercase letter'
        );
      });
      cy.assertDisplayedPassword(generatedPassphrase);
    });
  });

  it('appends a number (0-99) to one word when "Includi Numeri" is checked without changing word count', () => {
    const targetWordCount = 5;

    cy.setWordCount(targetWordCount);
    cy.setSeparator('-');
    cy.toggleCheckbox('Iniziali Maiuscole', false);
    cy.toggleCheckbox('Includi Numeri', true);

    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: targetWordCount,
        separator: '-',
        capitalize: false,
        number: true,
      });

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      const words = generatedPassphrase.split('-');

      expect(words).to.have.length(targetWordCount);

      const wordsWithNumber = words.filter((word) => lowercaseWordWithNumberPattern.test(word));
      const plainWords = words.filter((word) => lowercaseWordPattern.test(word));

      expect(wordsWithNumber, 'exactly one word must have a trailing number').to.have.length(1);
      expect(plainWords).to.have.length(targetWordCount - 1);

      const numericMatch = wordsWithNumber[0].match(lowercaseWordWithNumberPattern);
      const appendedNumber = Number(numericMatch[1]);
      expect(appendedNumber).to.be.within(0, 99);

      cy.assertDisplayedPassword(generatedPassphrase);
    });
  });

  it('combines all passphrase options and updates screen on consecutive generations', () => {
    const targetWordCount = 6;
    const targetSeparator = '.';

    cy.setWordCount(targetWordCount);
    cy.setSeparator(targetSeparator);
    cy.toggleCheckbox('Iniziali Maiuscole', true);
    cy.toggleCheckbox('Includi Numeri', true);

    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((firstInterception) => {
      const requestPayload = parseRequestBody(firstInterception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: targetWordCount,
        separator: targetSeparator,
        capitalize: true,
        number: true,
      });

      const firstPassphrase = firstInterception.response.body.password;
      const words = firstPassphrase.split(targetSeparator);
      expect(words).to.have.length(targetWordCount);

      const wordsWithNumber = words.filter((word) => capitalizedWordWithNumberPattern.test(word));
      const plainCapitalizedWords = words.filter((word) => capitalizedWordPattern.test(word));
      expect(wordsWithNumber).to.have.length(1);
      expect(plainCapitalizedWords).to.have.length(targetWordCount - 1);

      cy.assertDisplayedPassword(firstPassphrase);

      // Click again and verify the displayed passphrase updates
      cy.clickGeneratePassword();

      cy.wait('@generatePasswordRequest').then((secondInterception) => {
        const secondPassphrase = secondInterception.response.body.password;
        expect(secondPassphrase).to.not.equal(firstPassphrase);
        cy.assertDisplayedPassword(secondPassphrase);
      });
    });
  });

  it('displays UI validation errors for out-of-range word count and overly long separator', () => {
    const wordCountError = 'Word count must be between 2 and 20.';
    const separatorError = 'Separator must be at most 3 characters long.';

    // 1. Word count below minimum (< 2)
    cy.setWordCount(1);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(400);
      expect(interception.response.body.error).to.equal(wordCountError);
    });
    cy.assertErrorVisible(wordCountError);

    // 2. Word count above maximum (> 20)
    cy.setWordCount(21);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(400);
      expect(interception.response.body.error).to.equal(wordCountError);
    });
    cy.assertErrorVisible(wordCountError);

    // 3. Valid word count but separator longer than 3 characters
    cy.setWordCount(4);
    cy.setSeparator('----');
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(400);
      expect(interception.response.body.error).to.equal(separatorError);
    });
    cy.assertErrorVisible(separatorError);

    // 4. Fix separator and verify error clears on successful generation
    cy.setSeparator('-');
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(200);
      cy.assertDisplayedPassword(interception.response.body.password);
    });
    cy.assertErrorNotPresent(separatorError);
  });

  it('preserves options independently and clears validation errors when switching between modes', () => {
    const wordCountError = 'Word count must be between 2 and 20.';

    // Configure Passphrase options and trigger a validation error
    cy.setWordCount(1);
    cy.setSeparator('_');
    cy.toggleCheckbox('Iniziali Maiuscole', true);
    cy.toggleCheckbox('Includi Numeri', true);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').its('response.statusCode').should('equal', 400);
    cy.assertErrorVisible(wordCountError);

    // Switch back to Password mode: error should clear and Password defaults remain intact
    cy.selectMode('Password');
    cy.assertErrorNotPresent(wordCountError);

    cy.getInputField('Lunghezza').should('exist');
    cy.get('flt-semantics[role="checkbox"][aria-label="Includi Numeri"]').should(
      'have.attr',
      'aria-checked',
      'true'
    );
    cy.get('flt-semantics[role="checkbox"][aria-label="Includi Simboli"]').should(
      'have.attr',
      'aria-checked',
      'true'
    );

    // Generate with untouched Password defaults to confirm length=16 is intact, then customize
    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'password',
        length: 16,
        number: true,
        symbol: true,
      });
      expect(interception.response.statusCode).to.equal(200);
      cy.assertDisplayedPassword(interception.response.body.password);
    });

    // Change Password options and generate a customized password
    cy.setLength(12);
    cy.toggleCheckbox('Includi Numeri', false);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(12);
      expect(requestPayload.number).to.be.false;
      expect(interception.response.statusCode).to.equal(200);
      cy.assertDisplayedPassword(interception.response.body.password);
    });

    // Switch back to Passphrase mode: previous Passphrase state should still be preserved
    cy.selectMode('Passphrase');
    cy.get('flt-semantics[role="checkbox"][aria-label="Iniziali Maiuscole"]').should(
      'have.attr',
      'aria-checked',
      'true'
    );
    cy.get('flt-semantics[role="checkbox"][aria-label="Includi Numeri"]').should(
      'have.attr',
      'aria-checked',
      'true'
    );

    // Submitting without editing confirms wordCount=1 and separator="_" were preserved
    cy.clickGeneratePassword();
    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: 1,
        separator: '_',
        capitalize: true,
        number: true,
      });
      expect(interception.response.statusCode).to.equal(400);
    });
    cy.assertErrorVisible(wordCountError);

    // Set valid word count and generate passphrase to verify error clears and screen updates
    cy.setWordCount(4);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload).to.deep.equal({
        mode: 'passphrase',
        wordCount: 4,
        separator: '_',
        capitalize: true,
        number: true,
      });
      expect(interception.response.statusCode).to.equal(200);
      const generatedPassphrase = interception.response.body.password;
      expect(generatedPassphrase.split('_')).to.have.length(4);
      cy.assertDisplayedPassword(generatedPassphrase);
    });
    cy.assertErrorNotPresent(wordCountError);
  });
});
