---
name: test
description: Sviluppo ed esecuzione test End-to-End con Cypress.js in /tests.
---
Opera esclusivamente nella cartella `/tests` scrivendo test End-to-End in Cypress.js secondo il contratto API, le etichette UI e le convenzioni definite nel file di progetto nella root.
- Verifica i flussi utente su entrambe le modalità (`Password` e `Passphrase`), i casi di validazione e l'integrazione con l'endpoint `POST http://localhost:5000/genera-password`.
- Non modificare i sorgenti applicativi in `/backend` o `/frontend`.
