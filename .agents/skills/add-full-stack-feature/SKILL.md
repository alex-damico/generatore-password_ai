---
name: add-full-stack-feature
description: >-
  Use this skill when the user asks to add or modify a full-stack feature
  spanning the .NET backend, Flutter Web frontend, Cypress E2E tests, and
  shared API/UI contract in docs/contract.md.
---

# Sviluppo Feature Full-Stack (`add-full-stack-feature`)

Procedura coordinata multi-agente per introdurre o estendere una funzionalità end-to-end rispettando il contratto condiviso in `docs/contract.md`, le regole di progetto/stack (`AGENTS.md`, `backend/AGENTS.md`, `frontend/AGENTS.md`, `tests/AGENTS.md`), i perimetri dei subagenti e il gate obbligatorio di code review.

## Passi

1. **Definisci e blocca il contratto in `docs/contract.md`:**
   - Prima di scrivere codice applicativo, aggiorna **solo** `docs/contract.md` (fonte di verità unica) con:
     - Endpoint, metodi HTTP, payload JSON, valori di default, limiti di validazione e codici HTTP (`200`, `201`, `204`, `400`, `404`).
     - Eventuali modifiche allo schema SQLite in `backend/data/passwords.db`.
     - Etichette UI esatte in **italiano** (campi, pulsanti, messaggi di conferma ed errore).
   - Se mancano dettagli ambigui (es. etichette UI o regole di validazione), chiarisci con l'utente prima di delegare.

2. **Delega in parallelo a `backend` e `frontend`:**
   - Una volta fissato il contratto in `docs/contract.md`, lancia in parallelo i due subagenti di dominio (vedi i template di delega in [handoff-checklist.md](./references/handoff-checklist.md)):
     - **`backend`** (solo `/backend`): implementa endpoint, validazioni, persistenza SQLite parametrizzata e relativi test/verifiche `.NET 11`, codice e commenti rigorosamente in inglese.
     - **`frontend`** (solo `/frontend`): implementa UI Flutter Web con etichette esatte in italiano da `docs/contract.md`, codice in inglese, usando `fvm` se presente nel `PATH` oppure `flutter`/`dart` direttamente (`[fvm] flutter test`, `[fvm] dart analyze --fatal-infos`).
   - Attendi il completamento di entrambi e verifica che non ci siano divergenze rispetto al contratto.

3. **Delega i test E2E a `test`:**
   - Invoca il subagente **`test`** (solo `/tests`) per aggiungere o aggiornare gli spec Cypress UI reali nel browser (interazione tramite etichette italiane, verifica aggiornamenti a schermo e validazioni; se la feature scrive su SQLite, aggiungi verifiche tramite i comandi MCP `sqlite-db`).
   - Verifica l'esecuzione E2E completa (puoi usare la skill `run-e2e-suite`).

4. **Allinea la documentazione di progetto:**
   - Aggiorna `README.md` (e `tests/README.md` se sono stati aggiunti/modificati scenari E2E) per evitare drift tra codice e documentazione.

5. **Gate di Code Review obbligatorio (`reviewer`):**
   - Invoca il subagente **`reviewer`** in sola lettura per revisionare l'intero diff rispetto a `docs/contract.md`, `AGENTS.md`, correttezza, edge case, sicurezza, perimetro agenti e copertura test.
   - Se il verdetto è `REQUEST_CHANGES` con uno o più `[BLOCKER]`:
     1. Riassegna ogni fix all'agente proprietario (`backend`, `frontend`, `test` o coordinatore).
     2. Riesegui le verifiche impattate (unit/widget/E2E).
     3. Richiama **`reviewer`** fino a ottenere verdetto `APPROVE`.

## Verifica Finale

Prima di considerare conclusa la feature, conferma che:
- `docs/contract.md`, `AGENTS.md`, `/backend`, `/frontend`, `/tests` e `README.md` siano completamente allineati.
- I test di backend, `[fvm] flutter test` / `[fvm] dart analyze --fatal-infos` e la suite E2E Cypress siano passati.
- `reviewer` abbia emesso verdetto **`APPROVE`**.
- Non rimangano processi daemon attivi sulle porte `5000` o `3000`.
