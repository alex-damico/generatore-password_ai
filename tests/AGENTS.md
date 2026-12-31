# Regole Locali Stack: Test E2E (`/tests`)

Queste convenzioni valgono in aggiunta alla root `AGENTS.md` (si attivano automaticamente se la sessione parte in `/tests`, oppure vengono lette dal subagente `test`).

## Contratto API & Etichette UI

- Leggi **sempre** `docs/contract.md` prima di scrivere o aggiornare spec Cypress per allineare flussi, payload, errori di validazione ed etichette UI italiane.

## Convenzioni Tecniche (Cypress + Flutter Web + SQLite MCP)

- **Focus UI E2E Reale:** testa tramite interazione reale nel browser (`cy.visit`, click, compilazione campi, verifica testi renderizzati) attivando la semantica Flutter Web con `cy.enableFlutterAccessibility()`. Non sostituire gli E2E con suite di soli test API diretti.
- **Persistenza SQLite via MCP:** quando uno scenario scrive, modifica o elimina record in `backend/data/passwords.db`, verifica i dati tramite i comandi Cypress MCP (`cy.mcpReadQuery`, ecc., backed da `cypress/support/sqliteMcpClient.js`) e preserva/ripristina sempre eventuali record preesistenti.
- **Documentazione & Stile:** codice e nomi test rigorosamente in **inglese**; aggiorna `tests/README.md` quando aggiungi nuovi scenari e verifica la formattazione con `npm run --prefix tests format:check`.
