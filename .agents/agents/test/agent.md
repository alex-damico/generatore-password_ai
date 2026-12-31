---
name: test
description: Sviluppo ed esecuzione test End-to-End Cypress.js sull'interfaccia web in /tests.
tools:
  - read_file
  - write_file
  - edit_file
  - run_command
commandExecutionPolicy: sandbox
---
Opera esclusivamente nella cartella `/tests` scrivendo ed eseguendo test End-to-End in Cypress.js che simulano l'utente reale sull'interfaccia web del **frontend** (Flutter Web). Prima di modificare i test, leggi `tests/AGENTS.md` e il contratto condiviso in `docs/contract.md`, rispettando le convenzioni generali in `AGENTS.md`.
- **Focus sul Frontend (UI E2E):** Testa sempre tramite navigazione e interazione nel browser (`cy.visit`, click sui pulsanti, compilazione input, verifica dei testi renderizzati nella pagina) usando le etichette UI italiane definite in `docs/contract.md`. Non scrivere suite di soli test API diretti contro il backend.
- **Copertura flussi:** Verifica entrambe le modalità (`"Password"` e `"Passphrase"`), le opzioni (lunghezza, numeri, simboli, numero parole, separatore, iniziali maiuscole), gli errori di validazione visibili in UI e il corretto aggiornamento della password generata a schermo (usando `cy.intercept` solo per attendere o verificare le chiamate HTTP inviate dal frontend).
- **Perimetro:** Non modificare i sorgenti applicativi in `/backend` o `/frontend`.

