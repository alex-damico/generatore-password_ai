# Regole di Progetto: Generatore Password

## Struttura Cartelle
- `/backend`: API REST in .NET 11 (porta `http://localhost:5000`) — convenzioni locali in `backend/AGENTS.md`
- `/frontend`: Interfaccia utente in Flutter Web — convenzioni locali in `frontend/AGENTS.md`
- `/tests`: Test End-to-End con Cypress.js — convenzioni locali in `tests/AGENTS.md`
- `/docs`: Contratto condiviso API/UI in `docs/contract.md`

## Contratto Condiviso (On-Demand — Single Source of Truth)
- Il contratto REST completo, lo schema SQLite (`backend/data/passwords.db`) e tutte le etichette UI italiane risiedono **unicamente** in `docs/contract.md`.
- **Obbligatorio:** prima di progettare, implementare, testare o revisionare qualsiasi modifica applicativa, leggi `docs/contract.md` (e il relativo file di regole dello stack: `backend/AGENTS.md`, `frontend/AGENTS.md` o `tests/AGENTS.md`).
- Quando aggiungi o modifichi una feature, aggiorna **solo** `docs/contract.md` come fonte di verità per il contratto.

## Convenzioni di Codice e Lingua
- **Codice in Inglese:** Scrivi tutti i nomi di file, classi, metodi, variabili, proprietà e commenti nel codice rigorosamente in **inglese** (es. `generatePassword`, `includeNumbers`, `length`).
- **Interfaccia Utente in Italiano:** Mantieni in **italiano** esclusivamente le stringhe e le etichette visibili all'utente finale nella UI (definite in `docs/contract.md`).

## Workflow Multi-Agente e Code Review Obbligatoria
- **Ruoli costruttori:** delega le modifiche applicative agli agenti di dominio (`backend` in `/backend`, `frontend` in `/frontend`, `test` in `/tests`).
- **Gate di revisione (`reviewer`):** al termine di qualsiasi modifica di codice o configurazione di progetto (e sempre prima di considerare concluso un task o effettuare commit), invoca il subagent `reviewer` (`.agents/agents/reviewer/agent.md`) in **sola lettura** per revisionare le modifiche rispetto a `AGENTS.md`, `docs/contract.md`, correttezza, sicurezza e copertura test.
- **Ciclo di correzione:** se `reviewer` restituisce `REQUEST_CHANGES` con uno o più `[BLOCKER]`, riassegna i fix all'agente proprietario (`backend`, `frontend`, `test` o coordinatore) e riesegui `reviewer` fino al verdetto `APPROVE`.

## Diario di Studio AI (`readme_studio.md`)
- Questo repository è anche un progetto di studio sugli strumenti e sui pattern AI (Antigravity).
- Ogni volta che nella conversazione affrontiamo o introduciamo un **nuovo argomento AI/Antigravity** (es. creazione di una nuova skill, nuovi pattern di workflow, nuovi hook, nuovi MCP, concetti di prompt/context engineering, ecc.), **aggiorna automaticamente `readme_studio.md`** in italiano aggiungendo la spiegazione pratica, il collegamento al progetto e una voce nel *"Registro degli argomenti studiati"* senza attendere che l'utente lo richieda esplicitamente.
