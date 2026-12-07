describe('Password Mode E2E Tests', () => {
  const digitsPattern = /[0-9]/;
  const symbolsPattern = /[!@#$%^&*()_+\-=[\]{}|;:,.<>?]/;
  const lettersOnlyPattern = /^[A-Za-z]+$/;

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
  });

  it('generates a password with exact length, at least one number and one symbol', () => {
    const targetLength = 20;

    // 1. Select 'Includi Numeri'
    cy.toggleCheckbox('Includi Numeri', true);

    // 2. Select 'Includi Simboli'
    cy.toggleCheckbox('Includi Simboli', true);

    // 3. Set 'Lunghezza'
    cy.setLength(targetLength);

    // 4. Click 'Genera Password'
    cy.clickGeneratePassword();

    // 5. Verify the API request, response, and screen update
    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);

      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(targetLength);
      expect(requestPayload.number).to.be.true;
      expect(requestPayload.symbol).to.be.true;

      expect(interception.response.statusCode).to.equal(200);
      const generatedPassword = interception.response.body.password;
      expect(generatedPassword).to.have.length(targetLength);
      expect(generatedPassword).to.match(digitsPattern, 'must contain at least one digit');
      expect(generatedPassword).to.match(symbolsPattern, 'must contain at least one symbol');

      cy.assertDisplayedPassword(generatedPassword);
    });

    // 6. Verify UI feedback snackbar appears on screen after copying
    cy.contains('flt-semantics', 'Password copiata negli appunti!').should('be.visible');
  });

  it('generates a default 16-character password with numbers and symbols', () => {
    const defaultLength = 16;

    // Copy button is hidden before a password is generated, and both checkboxes are checked by default
    cy.contains('flt-semantics[role="button"]', 'Copia password').should('not.exist');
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

    // Click 'Genera Password' directly
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(defaultLength);
      expect(requestPayload.number).to.be.true;
      expect(requestPayload.symbol).to.be.true;

      const generatedPassword = interception.response.body.password;
      expect(generatedPassword).to.have.length(defaultLength);
      expect(generatedPassword).to.match(digitsPattern);
      expect(generatedPassword).to.match(symbolsPattern);

      // Verify copy button is now visible and screen password matches
      cy.assertDisplayedPassword(generatedPassword);
    });
  });

  it('generates a password with numbers only when symbols are excluded', () => {
    const targetLength = 14;

    cy.setLength(targetLength);
    cy.toggleCheckbox('Includi Numeri', true);
    cy.toggleCheckbox('Includi Simboli', false);

    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);

      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(targetLength);
      expect(requestPayload.number).to.be.true;
      expect(requestPayload.symbol).to.be.false;

      const generatedPassword = interception.response.body.password;
      expect(generatedPassword).to.have.length(targetLength);
      expect(generatedPassword).to.match(digitsPattern, 'must contain at least one digit');
      expect(generatedPassword).to.not.match(symbolsPattern, 'must not contain any symbols');

      cy.assertDisplayedPassword(generatedPassword);
    });
  });

  it('generates a password with symbols only when numbers are excluded', () => {
    const targetLength = 12;

    cy.setLength(targetLength);
    cy.toggleCheckbox('Includi Numeri', false);
    cy.toggleCheckbox('Includi Simboli', true);

    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);

      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(targetLength);
      expect(requestPayload.number).to.be.false;
      expect(requestPayload.symbol).to.be.true;

      const generatedPassword = interception.response.body.password;
      expect(generatedPassword).to.have.length(targetLength);
      expect(generatedPassword).to.not.match(digitsPattern, 'must not contain digits');
      expect(generatedPassword).to.match(symbolsPattern, 'must contain at least one symbol');

      cy.assertDisplayedPassword(generatedPassword);
    });
  });

  it('generates a letters-only password when both numbers and symbols are excluded', () => {
    const targetLength = 18;

    cy.setLength(targetLength);
    cy.toggleCheckbox('Includi Numeri', false);
    cy.toggleCheckbox('Includi Simboli', false);

    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);

      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(targetLength);
      expect(requestPayload.number).to.be.false;
      expect(requestPayload.symbol).to.be.false;

      const generatedPassword = interception.response.body.password;
      expect(generatedPassword).to.have.length(targetLength);
      expect(generatedPassword).to.match(lettersOnlyPattern, 'must contain ASCII letters only');

      cy.assertDisplayedPassword(generatedPassword);
    });
  });

  it('updates the displayed password on screen across consecutive generations', () => {
    cy.setLength(24);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((firstInterception) => {
      const firstPassword = firstInterception.response.body.password;
      cy.assertDisplayedPassword(firstPassword);

      cy.clickGeneratePassword();

      cy.wait('@generatePasswordRequest').then((secondInterception) => {
        const secondPassword = secondInterception.response.body.password;
        expect(secondPassword).to.not.equal(firstPassword);
        cy.assertDisplayedPassword(secondPassword);
      });
    });
  });

  it('displays a validation error in the UI when length exceeds 256 and clears it on valid generation', () => {
    const expectedError = 'Length must not exceed 256.';

    cy.setLength(300);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      const requestPayload = parseRequestBody(interception.request.body);
      expect(requestPayload.mode).to.equal('password');
      expect(requestPayload.length).to.equal(300);
      expect(interception.response.statusCode).to.equal(400);
      expect(interception.response.body.error).to.equal(expectedError);
    });

    cy.assertErrorVisible(expectedError);

    // Fix length and regenerate to verify error disappears and valid password is shown
    cy.setLength(16);
    cy.clickGeneratePassword();

    cy.wait('@generatePasswordRequest').then((interception) => {
      expect(interception.response.statusCode).to.equal(200);
      const generatedPassword = interception.response.body.password;
      expect(generatedPassword).to.have.length(16);
      cy.assertDisplayedPassword(generatedPassword);
    });

    cy.assertErrorNotPresent(expectedError);
  });
});
