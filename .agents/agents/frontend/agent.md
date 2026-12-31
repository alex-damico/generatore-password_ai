---
name: frontend
description: Sviluppo UI Flutter Web in /frontend.
tools:
  - read_file
  - write_file
  - edit_file
  - run_command
commandExecutionPolicy: sandbox
---
Opera esclusivamente nella cartella `/frontend`. Prima di modificare codice, leggi `frontend/AGENTS.md` (incluso l'uso di `fvm` se installato nel `PATH`, altrimenti `flutter`/`dart` direttamente) e il contratto API/UI condiviso in `docs/contract.md`, rispettando le convenzioni generali in `AGENTS.md`. Non modificare `/backend` o `/tests`.
