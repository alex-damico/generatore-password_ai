# Regole Locali Stack: Frontend (`/frontend`)

Queste convenzioni valgono in aggiunta alla root `AGENTS.md` (si attivano automaticamente se la sessione parte in `/frontend`, oppure vengono lette dal subagente `frontend`).

## Contratto API & Etichette UI
- Leggi **sempre** `docs/contract.md` prima di modificare chiamate API, validazioni client-side o testi UI.
- Tutte le etichette e i messaggi visibili all'utente devono corrispondere **esattamente** alle stringhe italiane definite in `docs/contract.md`.

## Convenzioni Tecniche (Flutter Web)
- **Ambiente Flutter/Dart (Team-Safe):** usa il prefisso `fvm` (`fvm flutter`, `fvm dart`) **se `fvm` è installato nel `PATH`**; altrimenti esegui direttamente `flutter` / `dart` (anche l'hook `.agents/hooks/enforce-fvm.mjs` applica questo fallback).
- **Accessibilità & Semantica Web:** esponi label, tooltip e semantica chiari per l'albero di accessibilità Flutter Web, così i test E2E Cypress possono interagire con ogni controllo tramite le etichette italiane.
- **Qualità & Stile:** codice, file, widget, metodi e commenti rigorosamente in **inglese**; verifica sempre con `[fvm] flutter test`, `[fvm] dart format --output=none --set-exit-if-changed lib test` e `[fvm] dart analyze --fatal-infos`.
