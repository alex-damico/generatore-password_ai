# Password Generator

A full-stack password and Italian passphrase generator with local SQLite credential storage, featuring a cryptographically secure **.NET 11 Minimal API** backend, a modern **Flutter Web** frontend, **Cypress.js** end-to-end tests, and a local **SQLite MCP server** plugin.

---

## Features

- **Cryptographically Secure Password Mode:** Generates random passwords (up to 256 characters) using .NET's `RandomNumberGenerator` with Fisher-Yates shuffle, with toggles for numbers and special symbols.
- **Italian Passphrase Mode:** Generates memorable Italian word passphrases (2–20 ASCII lowercase words) with customizable separator (up to 3 characters), optional title-case capitalization, and optional random number (`0`–`99`) appended to a random word.
- **Save Passwords Locally (SQLite):** Save any generated password or passphrase with a service name and username into a local SQLite database (`backend/data/passwords.db`), automatically created on startup and excluded from Git.
- **Dedicated Saved Services Screen, Search & Editing:** Navigate between `"Generatore"` and `"Servizi Salvati"` to browse and search saved credentials (`GET /saved-passwords?search=...` by service name or username, case-insensitive), inspect full details (`serviceName`, `username`, `password`, `createdAt`), edit existing entries inline (`PUT /saved-passwords/{id}`), toggle password visibility (masked by default), copy to clipboard, or delete entries.
- **Light & Dark Theme:** Built-in Material 3 light/dark mode toggle (`"Passa alla modalità scura"` / `"Passa alla modalità chiara"`) with preference persisted in browser `localStorage`.
- **Interactive API Documentation:** Built-in OpenAPI specification with Scalar UI.
- **Automated E2E & Widget Testing:** Cypress browser E2E suites covering password mode, passphrase mode, and saved passwords (with direct SQLite persistence verification via the `sqlite-db` MCP server), plus Flutter unit and widget tests.
- **AI Agent, Skills, Hooks & MCP Ready:** Includes project rules (`AGENTS.md`), specialized agent definitions (`backend`, `frontend`, `test`, plus read-only `reviewer` gate), reusable project skills (`.agents/skills/` for `run-e2e-suite`, `add-full-stack-feature`, and `watch-github-issues`), lifecycle hooks (`.agents/hooks.json` for `fvm` enforcement, auto-formatting on edit, and `Stop` style verification), unified `.editorconfig` + Prettier rules, and portable Node.js MCP plugins (`.agents/plugins/sqlite-db/` and `.agents/plugins/github-issues/`).

---

## Tech Stack & Architecture

```text
generatore-password_ai/
├── AGENTS.md                        # Shared API contract, UI labels, and project conventions
├── .editorconfig                    # Unified coding style rules across backend, frontend, and tests
├── .agents/
│   ├── agents/                      # Specialized agent definitions (backend, frontend, test, reviewer)
│   ├── skills/                      # On-demand project skills (run-e2e-suite, add-full-stack-feature, watch-github-issues)
│   ├── hooks.json                   # Agent lifecycle hooks (PreToolUse, PostToolUse, Stop)
│   ├── hooks/                       # Hook scripts and automated Node test suites
│   └── plugins/
│       ├── sqlite-db/               # Portable local SQLite MCP server plugin (Node.js)
│       └── github-issues/           # Portable GitHub Issues MCP server plugin (owner-approved ai-task polling)
├── backend/                         # REST API built with .NET 11 Minimal API + SQLite
│   └── data/passwords.db            # Local SQLite database (auto-created, gitignored)
├── frontend/                        # User interface built with Flutter Web
└── tests/                           # End-to-end test suite using Cypress + Prettier
```

- **Backend:** .NET 11, ASP.NET Core Minimal API, Entity Framework Core (`Microsoft.EntityFrameworkCore.Sqlite`), Scalar OpenAPI Reference
- **Frontend:** Flutter Web (Dart), Material 3, FVM (Flutter Version Management)
- **E2E Testing:** Cypress 16+, Prettier, Node.js
- **Agent Hooks & MCP Plugin:** Node.js 22+ built-in `node:sqlite` and `node:test` (zero external dependencies)

---

## API Specification

Base URL: `http://localhost:5000` (CORS enabled).

### 1. `POST /genera-password`

Generates either a random password (default) or an Italian passphrase.

#### Password Mode (`mode` omitted or `"password"`)

```json
{
  "mode": "password",
  "length": 16,
  "number": true,
  "symbol": true
}
```

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | `string` | `"password"` | Optional generation mode (`"password"` or `"passphrase"`) |
| `length` | `integer` | `16` | Password length (`1`–`256`) |
| `number` | `boolean` | `true` | Include numeric digits (`0`–`9`) |
| `symbol` | `boolean` | `true` | Include special symbols |

#### Passphrase Mode (`"mode": "passphrase"`)

```json
{
  "mode": "passphrase",
  "wordCount": 4,
  "separator": "-",
  "capitalize": false,
  "number": false
}
```

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | `string` | *(required)* | Must be `"passphrase"` |
| `wordCount` | `integer` | `4` | Number of Italian words (`2`–`20`, ASCII lowercase without accents) |
| `separator` | `string` | `"-"` | Separator string between words (up to `3` characters, e.g. `"-"`, `"_"`, `"."`, `" "`, `""`) |
| `capitalize` | `boolean` | `false` | Capitalize the first letter of each word |
| `number` | `boolean` | `false` | Append a random number (`0`–`99`) to one random word without changing the word count |

#### Success Response (`200 OK`)

```json
{
  "password": "treno-nuvola-lampada-fiume"
}
```

#### Validation Error (`400 Bad Request`)

```json
{
  "error": "Word count must be between 2 and 20."
}
```

---

### 2. Saved Passwords API (Local SQLite)

Persists records in `backend/data/passwords.db` inside table `saved_passwords` (`id`, `service_name`, `username`, `password`, `created_at` in ISO 8601 UTC).

| Method | Endpoint | Description | Responses |
|---|---|---|---|
| `GET` | `/saved-passwords` | List saved services ordered by newest first (`id DESC`), with optional case-insensitive `?search=...` filter (max `100` chars) matching `serviceName` or `username` | `200 OK` (JSON array), `400 Bad Request` |
| `GET` | `/saved-passwords/{id}` | Get full details of a single saved service | `200 OK`, `404 Not Found` |
| `POST` | `/saved-passwords` | Save a new service credential | `201 Created`, `400 Bad Request` |
| `PUT` | `/saved-passwords/{id}` | Update an existing service credential (`serviceName`, `username`, `password`), preserving `id` and `createdAt` | `200 OK`, `400 Bad Request`, `404 Not Found` |
| `DELETE` | `/saved-passwords/{id}` | Delete a saved service by ID | `204 No Content`, `404 Not Found` |

#### `POST /saved-passwords` & `PUT /saved-passwords/{id}` Request Body

```json
{
  "serviceName": "GitHub",
  "username": "mario.rossi",
  "password": "treno-nuvola-lampada-fiume"
}
```

Validation rules (`400 Bad Request` -> `{"error": "..."}`):
- `serviceName`: required (non-blank after trim), max `100` characters
- `username`: required (non-blank after trim), max `150` characters
- `password`: required (non-blank after trim), max `256` characters

#### Saved Password Object (`200 OK` / `201 Created`)

```json
{
  "id": 1,
  "serviceName": "GitHub",
  "username": "mario.rossi",
  "password": "treno-nuvola-lampada-fiume",
  "createdAt": "2026-12-06T11:00:00Z"
}
```

#### Interactive Documentation

When running the backend locally, interactive API documentation is available via Scalar:
- **Scalar UI:** [http://localhost:5000/scalar/v1](http://localhost:5000/scalar/v1)
- **OpenAPI Schema:** [http://localhost:5000/openapi/v1.json](http://localhost:5000/openapi/v1.json)

---

## Local SQLite MCP Plugin

The repository includes a portable MCP server plugin in `.agents/plugins/sqlite-db/` (`plugin.json`, `mcp_config.json`, `server.mjs`) that connects AI agents directly to `backend/data/passwords.db` with zero external dependencies (using Node.js 22's built-in `node:sqlite`).

Available MCP tools:
- `list_tables`: list user tables in the SQLite database
- `describe_table`: inspect column definitions for a table
- `read_query`: run read-only `SELECT` / `PRAGMA` / `EXPLAIN` / `WITH` queries
- `write_query`: run write SQL statements (`INSERT`, `UPDATE`, `DELETE`, `CREATE`, `DROP`)

The Cypress E2E test suite (`tests/cypress/e2e/saved-passwords.cy.js`) also uses this MCP server via Cypress Node tasks (`tests/cypress/support/sqliteMcpClient.js`) to assert real SQLite persistence while snapshotting and restoring any pre-existing local records.

## GitHub Issues MCP Plugin (`github-issues`)

The repository also includes a zero-dependency, tokenless Node.js MCP plugin in `.agents/plugins/github-issues/` (`plugin.json`, `mcp_config.json`, `server.mjs`, `github-issues-client.mjs`) paired with the `watch-github-issues` skill for safe *Human-in-the-Loop* issue polling and branch/PR workflows on the public repository `alex-damico/generatore-password_ai`:
- `poll_ai_tasks`: checks open issues (excluding PRs) for unhandled comments containing `ai-task` authored strictly by `alex-damico`, using HTTP `ETag` (`304 Not Modified`) on both comments and individual issues without requiring any `GITHUB_TOKEN`.
- `get_issue_details`: fetches full issue details and comments by issue number.
- `mark_ai_task_handled`: persists handled trigger comment IDs (`accepted`, `declined`, `completed`) in `.local/github-issues-state.json` (gitignored).
- `create_pull_request`: validates the pushed feature branch (`feat/issue-<n>-<slug>`) and builds a pre-filled 1-click GitHub Pull Request URL targeting `main` (automatically appending `Closes #<n>`), keeping `main` protected and avoiding any write-scoped `GITHUB_TOKEN`.

Run the plugin's unit test suite with:
```bash
node --test .agents/plugins/github-issues/github-issues-client.test.mjs
```

---

## Agent Lifecycle Hooks & Unified Coding Style

Shared formatting rules are defined in the root `.editorconfig`, `frontend/analysis_options.yaml`, and `tests/.prettierrc.json`, and enforced deterministically through `.agents/hooks.json`:

| Hook | Event | Target | Behavior |
|---|---|---|---|
| `fvm-enforce` | `PreToolUse` | `run_command` | Rewrites bare `flutter` / `dart` commands in command position to `fvm flutter` / `fvm dart` when `fvm` is installed in `PATH` (preserves quotes, comments, paths, and `BypassSandbox` approval prompts). |
| `style-format-on-edit` | `PostToolUse` | `edit_file\|write_file` | Auto-formats edited files on disk using `dotnet format whitespace` (`backend/*.cs`), `fvm dart format` / `dart format` (`frontend/*.dart`), and Prettier (`tests/*.{js,mjs,cjs,json}`). |
| `style-check-on-stop` | `Stop` | Modified files (`git status -z`) | Verifies formatting across all 3 areas plus `dart analyze --fatal-infos` on modified frontend files before ending a turn, returning `decision: "continue"` if issues remain (with `continuationActive` loop protection and shared timeout budget). |

### Local Opt-Out (Team-Safe)

Hooks degrade gracefully if a tool (`fvm`, `dotnet`, `dart`, `prettier`) is not installed on a developer's machine, and can be disabled locally via environment variables without modifying Git-tracked files:
- `DISABLE_FVM_HOOK=1` — disables automatic `fvm` prefix rewriting
- `DISABLE_STYLE_HOOK=1` — disables both `style-format-on-edit` and `style-check-on-stop`

### Running Hook Tests & Manual Formatters

```bash
# Run automated hook unit & CLI contract tests
node --test .agents/hooks/enforce-fvm.test.mjs .agents/hooks/style-hooks.test.mjs

# Format / verify each stack manually (omit `fvm` if FVM is not installed)
dotnet format whitespace --folder backend --verify-no-changes
cd frontend && fvm dart format lib test && fvm dart analyze --fatal-infos
npm run --prefix tests format:check   # or: npm run --prefix tests format
```

---

## Prerequisites

Ensure you have the following installed on your machine:
- [.NET SDK](https://dotnet.microsoft.com/) (.NET 11 supported)
- [Flutter SDK](https://flutter.dev/) (optionally managed with [FVM](https://fvm.app/); omit the `fvm` prefix in commands below if FVM is not installed)
- [Node.js](https://nodejs.org/) (v22+ recommended for the SQLite MCP server and Cypress) & `npm`
- Google Chrome (for web debugging and Cypress tests)

---

## Getting Started & Verifying Tests

To run the application or verify that end-to-end tests are passing, open **three separate terminal windows** and follow the sequence below:

### 1. Terminal 1: Run the Backend (.NET)

Navigate to the `backend` directory and start the ASP.NET Core server:

```bash
cd backend
dotnet restore
dotnet run
```

The API will listen at `http://localhost:5000` with CORS enabled and automatically initialize `backend/data/passwords.db`.

---

### 2. Terminal 2: Run the Frontend (Flutter Web)

In a second terminal window, start Flutter Web on port `3000` (omit `fvm` if using a global Flutter installation):

```bash
cd frontend
fvm flutter pub get
fvm flutter run -d web-server --web-port 3000
```

> **Tip:** Using `-d web-server` starts the web server on `http://localhost:3000` without opening an extra Chrome window. This is recommended when running Cypress tests, as Cypress launches its own browser instance. For manual development and preview, you can use `-d chrome` instead.

---

### 3. Terminal 3: Run End-to-End Tests (Cypress)

Once both the backend (port `5000`) and frontend (port `3000`) are active, open a third terminal window to run the tests:

```bash
cd tests
npm install   # Run once if dependencies are not yet installed
```

Choose one of the execution modes (see [tests/README.md](tests/README.md) for full details):

```bash
# Option A: Headless mode against an already running frontend on http://localhost:3000
npm run cy:run

# Option B: Interactive Cypress Test Runner UI
npm run cy:open

# Option C: Automated E2E script (builds/serves frontend and runs Cypress)
npm run test:e2e
```

### Optional: Run Flutter Unit & Widget Tests

```bash
cd frontend
fvm flutter test
```

---

## Project Conventions

- **Code Language:** All backend, frontend, test, and plugin code (files, classes, methods, variables, comments) is written in **English**.
- **User Interface Language:** User-facing strings and labels in the UI are localized in **Italian** (see `AGENTS.md` for the full contract):
  - Navigation & Theme: `"Generatore"`, `"Servizi Salvati"`, `"Passa alla modalità scura"` / `"Passa alla modalità chiara"`
  - Generator (Password & Passphrase): `"Password"`, `"Passphrase"`, `"Lunghezza"`, `"Includi Numeri"`, `"Includi Simboli"`, `"Numero di Parole"`, `"Separatore"`, `"Iniziali Maiuscole"`, `"Genera Password"`
  - Save form: `"Nome Servizio"`, `"Username"`, `"Salva Password"`, `"Password salvata"`, `"Inserisci nome servizio e username"`
  - Saved Services screen: `"Servizi Salvati"`, `"Cerca servizio"`, `"Pulisci ricerca"`, `"Nessun servizio salvato"`, `"Nessun risultato trovato"`, `"Creata il"`, `"Mostra password"` / `"Nascondi password"`, `"Copia"`, `"Modifica"`, `"Salva modifiche"`, `"Annulla"`, `"Servizio aggiornato"`, `"Inserisci nome servizio, username e password"`, `"Elimina"`
