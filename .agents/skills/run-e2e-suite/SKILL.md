---
name: run-e2e-suite
description: >-
  Use this skill when the user asks to run Cypress E2E tests, verify the full
  stack (.NET backend + Flutter Web frontend + SQLite), or execute one or more
  Cypress specs in /tests.
---

# Esecuzione Suite E2E (`run-e2e-suite`)

Procedura standard per compilare il frontend Flutter Web, assicurarsi che il backend .NET 11 sia attivo su `http://localhost:5000`, eseguire i test Cypress in `/tests` e pulire i processi avviati.

## Passi

1. **Verifica dipendenze di `/tests`:**
   - Controlla che `tests/node_modules` esista; se manca esegui:
     `npm install --prefix tests`

2. **Compila il frontend Flutter Web (`fvm` se presente nel `PATH`, altrimenti `flutter`):**
   - Esegui:
     `cd frontend && fvm flutter build web` *(se `fvm` non è installato nel `PATH`, usa `cd frontend && flutter build web`)*
   - *(Solo se l'utente ha già un frontend attivo su `http://localhost:3000` o su un'altra porta, puoi saltare la build e usare direttamente `npm run --prefix tests cy:run`, impostando eventualmente `CYPRESS_BASE_URL`.)*

3. **Assicurati che il backend .NET 11 sia pronto su `http://localhost:5000`:**
   - Verifica prima se il backend è già in ascolto:
     `node .agents/skills/run-e2e-suite/scripts/wait-for-backend.mjs --timeout 2000`
   - Se lo script esce con errore (backend non ancora attivo), avvia il backend in background come processo daemon (`IsDaemon: true`):
     `dotnet run --project backend`
   - Attendi che risponda `200 OK` su `GET http://localhost:5000/saved-passwords` usando lo script helper [wait-for-backend.mjs](./scripts/wait-for-backend.mjs):
     `node .agents/skills/run-e2e-suite/scripts/wait-for-backend.mjs --timeout 30000`
   - **Nota sul database SQLite:** `tests/cypress/e2e/saved-passwords.cy.js` salva e ripristina automaticamente i record preesistenti di `backend/data/passwords.db` tramite il server MCP `sqlite-db`. Non svuotare manualmente il DB prima dell'esecuzione.

4. **Esegui i test Cypress:**
   - **Suite completa** (avvia automaticamente `serve -s ../frontend/build/web -l 3000` e poi esegue `cypress run`):
     `npm run --prefix tests test:e2e`
   - **Singolo spec** (se richiesto dall'utente, scegliendo tra `password-generator.cy.js`, `passphrase-generator.cy.js`, `saved-passwords.cy.js`):
     se la porta `3000` non è già attiva, avvia il frontend statico in background (`IsDaemon: true`) con `npm run --prefix tests serve:frontend`, attendi la readiness con `node .agents/skills/run-e2e-suite/scripts/wait-for-backend.mjs --url http://localhost:3000 --timeout 10000`, poi esegui:
     `npm run --prefix tests cy:run -- --spec cypress/e2e/<nome-spec>.cy.js`

5. **Pulizia finale obbligatoria:**
   - Se hai avviato il backend (o il server statico frontend) in background durante questa esecuzione, **terminalo sempre** a fine test con `manage_task` (`kill`) per lasciare libere le porte `5000` e `3000`.
   - In caso di fallimento, leggi i log del daemon backend (`manage_task` `status`) **prima** di terminarlo.

## Verifica e Report

- Riporta sempre il riepilogo per ogni spec eseguito (test passati, falliti, saltati e durata).
- Nota: `tests/cypress.config.js` imposta `video: false` e `screenshotOnRunFailure: false`; per la diagnosi fai riferimento all'output di Cypress e ai log del backend.
- Se falliscono controlli legati alla persistenza in `saved-passwords.cy.js`, ispeziona lo schema e i record di `backend/data/passwords.db` con i tool MCP `sqlite-db` (`list_tables`, `describe_table`, `read_query`).
