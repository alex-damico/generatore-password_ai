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
Opera esclusivamente nella cartella `/frontend` seguendo le etichette UI, il contratto API e la convenzione Flutter (`fvm` se installato nel `PATH`, altrimenti `flutter`/`dart` direttamente) definiti in `AGENTS.md`. Non modificare `/backend` o `/tests`.
