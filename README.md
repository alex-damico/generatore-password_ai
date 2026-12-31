# Agentic AI Engineering Lab — Full-Stack Password Generator Sandbox

> **Purpose of this repository:** This is a hands-on **AI Engineering & Agentic Workflow lab**.  
> The Password Generator application (**.NET 11 Minimal API** + **Flutter Web** + **SQLite** + **Cypress E2E**) is intentionally used as a realistic multi-stack **sandbox** to design, test, and document production-grade AI development patterns—moving beyond prompt-driven *"vibe coding"* into deterministic, auditable, and secure agent orchestration.

[![Study Journal (IT)](https://img.shields.io/badge/AI_Study_Journal-readme__studio.md_%28IT%29-blue)](readme_studio.md)
[![Shared Contract](https://img.shields.io/badge/Agent_Contract-docs%2Fcontract.md-green)](docs/contract.md)
[![Zero-Dep MCP](https://img.shields.io/badge/Custom_MCP_Plugins-2_Zero--Dep_Node.js-purple)](#3-zero-dependency-custom-mcp-plugins)
[![Hooks Tested](https://img.shields.io/badge/Lifecycle_Hooks-PreToolUse_%7C_PostToolUse_%7C_Stop-orange)](#2-deterministic-lifecycle-hooks--defense-in-depth)

📖 **Looking for the reasoning behind each pattern?** Read the continuously updated AI Study Journal in Italian: **[`readme_studio.md`](readme_studio.md)**.

---

## Why This Sandbox Exists

Real-world software teams rarely work on single-file scripts. They maintain multi-language repositories where backend contracts, frontend UI, database persistence, formatting rules, and E2E tests must stay strictly aligned.

This project explores how to **engineer guardrails around AI coding agents** so they can safely ship full-stack features across three different stacks (`.NET`, `Flutter/Dart`, `Cypress/JS`):

- **Contract-driven development & Context Engineering** with a lean always-on root [`AGENTS.md`](AGENTS.md), hierarchical stack rules (`backend/AGENTS.md`, `frontend/AGENTS.md`, `tests/AGENTS.md`), and a single on-demand source of truth ([`docs/contract.md`](docs/contract.md)).
- **Role isolation & least privilege** via scoped subagents and a mandatory read-only code reviewer gate.
- **Deterministic enforcement** through lifecycle hooks (`PreToolUse`, `PostToolUse`, `Stop`) backed by automated unit tests.
- **Zero-dependency custom MCP servers** for direct database inspection and tokenless GitHub issue workflows.
- **Progressive-disclosure Skills** that keep agent context lean until a multi-step runbook is actually needed.
- **Security against Indirect Prompt Injection** with owner-verified triggers, *Human-in-the-Loop* approval, and branch/PR isolation.

---

## End-to-End Agentic Workflow

```mermaid
flowchart TD
    Issue["Public GitHub Issue + Owner Comment ('ai-task')"] --> MCP["github-issues MCP Plugin (Tokenless, ETag 304)"]
    MCP --> HITL{"Human-in-the-Loop Approval"}
    HITL -- Declined --> Track["Mark Handled in Local State"]
    HITL -- Approved --> Branch["Create Isolated Branch (feat/issue-N-slug)"]
    Branch --> Contract["Update Shared Contract (docs/contract.md)"]
    Contract --> BE["Subagent: backend (/backend - .NET 11 + SQLite)"]
    Contract --> FE["Subagent: frontend (/frontend - Flutter Web)"]
    BE --> Hooks["Deterministic Hooks (PreToolUse / PostToolUse / Stop)"]
    FE --> Hooks
    Hooks --> E2E["Subagent: test (/tests - Cypress + sqlite-db MCP)"]
    E2E --> Review{"Read-Only Gate: reviewer Subagent"}
    Review -- REQUEST_CHANGES / BLOCKER --> Fix["Reassign Fix to Owner Subagent"]
    Fix --> Hooks
    Review -- APPROVE --> PR["Push via SSH + 1-Click PR Link to main (Closes #N)"]
```

---

## AI Engineering Patterns Implemented (Quick Map)

Every pattern below is implemented with working code, configuration, and tests inside this repository:

| Pillar | Where in the Repo | Key Engineering Concept |
| :--- | :--- | :--- |
| **1. Persistent Rules & Context Engineering** | [`AGENTS.md`](AGENTS.md), [`docs/contract.md`](docs/contract.md), `*/AGENTS.md` | Lean always-on root rules (~2.8 KB, down 70% from 9.5 KB) pointing to a single on-demand API/UI contract (`docs/contract.md`) plus stable hierarchical stack rules (`backend/`, `frontend/`, `tests/`) to stay well below Antigravity's 24 KB per-file / 20K-token rule budgets without duplicating contracts. |
| **2. Scoped Subagents & Review Gate** | [`.agents/agents/`](.agents/agents/) (`backend`, `frontend`, `test`, `reviewer`) | Domain isolation per directory + **least privilege** (all sandboxed; [`reviewer`](.agents/agents/reviewer/agent.md) has **read-only** tools and acts as a mandatory `APPROVE` / `REQUEST_CHANGES` gate). |
| **3. Deterministic Lifecycle Hooks** | [`.agents/hooks.json`](.agents/hooks.json), [`.agents/hooks/`](.agents/hooks/) | Deterministic Node.js scripts on `PreToolUse`, `PostToolUse`, and `Stop` that enforce `fvm` safely, auto-format on edit, and verify style + `dart analyze --fatal-infos` before finishing a turn. |
| **4. Custom MCP Plugins** | [`sqlite-db`](.agents/plugins/sqlite-db/server.mjs), [`github-issues`](.agents/plugins/github-issues/server.mjs) | Portable, **zero-dependency** Node.js 22+ MCP servers: direct SQLite inspection (`node:sqlite`, reused by Cypress E2E) and tokenless GitHub issue polling with ETag caching. |
| **5. On-Demand Skills** | [`add-full-stack-feature`](.agents/skills/add-full-stack-feature/SKILL.md), [`run-e2e-suite`](.agents/skills/run-e2e-suite/SKILL.md), [`watch-github-issues`](.agents/skills/watch-github-issues/SKILL.md) | **Progressive disclosure** runbooks loaded only when triggered, complete with executable helpers ([`wait-for-backend.mjs`](.agents/skills/run-e2e-suite/scripts/wait-for-backend.mjs)) and on-demand delegation references ([`handoff-checklist.md`](.agents/skills/add-full-stack-feature/references/handoff-checklist.md)). |

---

## Deep Dive: Guardrails, Security & Architecture

### 1. Multi-Agent Isolation & Mandatory Review Gate
Instead of letting a single prompt mutate the entire repository unchecked, responsibilities are split across four specialized agent definitions in [`.agents/agents/`](.agents/agents/):

| Subagent | Definition | Scope | Allowed Tools |
| :--- | :--- | :--- | :--- |
| **`backend`** | [`.agents/agents/backend/agent.md`](.agents/agents/backend/agent.md) | `/backend` only (.NET 11 + SQLite) | `read_file`, `write_file`, `edit_file`, `run_command` |
| **`frontend`** | [`.agents/agents/frontend/agent.md`](.agents/agents/frontend/agent.md) | `/frontend` only (Flutter Web) | `read_file`, `write_file`, `edit_file`, `run_command` |
| **`test`** | [`.agents/agents/test/agent.md`](.agents/agents/test/agent.md) | `/tests` only (Cypress E2E) | `read_file`, `write_file`, `edit_file`, `run_command` |
| **`reviewer`** | [`.agents/agents/reviewer/agent.md`](.agents/agents/reviewer/agent.md) | Entire repo (**read-only**) | `read_file`, `run_command` |

Before any task is considered complete, `reviewer` audits the diff against `docs/contract.md` and `AGENTS.md`, security constraints, edge cases, and test coverage, issuing either `APPROVE` or `REQUEST_CHANGES` (`[BLOCKER]` findings trigger an automatic fix loop back to the owning subagent).

### 2. Deterministic Lifecycle Hooks & *Defense in Depth*
Prompt rules alone can occasionally be missed by an LLM. Here, shared formatting rules (`.editorconfig`, `frontend/analysis_options.yaml`, `tests/.prettierrc.json`) are enforced **deterministically** via [`.agents/hooks.json`](.agents/hooks.json):

| Hook | Event | Target | Behavior |
| :--- | :--- | :--- | :--- |
| `fvm-enforce` | `PreToolUse` | `run_command` | Rewrites bare `flutter` / `dart` commands in command position to `fvm flutter` / `fvm dart` when `fvm` is installed in `PATH` (preserves quotes, comments, paths, and `BypassSandbox` prompts). |
| `style-format-on-edit` | `PostToolUse` | `edit_file\|write_file` | Auto-formats edited files on disk using `dotnet format whitespace` (`backend/*.cs`), `fvm dart format` / `dart format` (`frontend/*.dart`), and Prettier (`tests/*.{js,mjs,cjs,json}`). |
| `style-check-on-stop` | `Stop` | Modified files (`git status -z`) | Verifies formatting across all 3 stacks plus `dart analyze --fatal-infos` on modified frontend files before ending a turn, returning `decision: "continue"` if issues remain (with `continuationActive` loop protection and shared timeout budget). |

**Team-safe portability:** Hooks degrade gracefully if a toolchain (`fvm`, `dotnet`, `dart`, `prettier`) is absent on a developer's machine and support local opt-out without touching Git-tracked files:
- `DISABLE_FVM_HOOK=1` — disables automatic `fvm` prefix rewriting
- `DISABLE_STYLE_HOOK=1` — disables both `style-format-on-edit` and `style-check-on-stop`

### 3. Zero-Dependency Custom MCP Plugins
Both plugins live inside [`.agents/plugins/`](.agents/plugins/) and run on **Node.js 22+ with zero external npm dependencies**:

- **`sqlite-db`** ([`.agents/plugins/sqlite-db/`](.agents/plugins/sqlite-db/)): connects agents directly to `backend/data/passwords.db` using Node's built-in `node:sqlite`.
  - Tools: `list_tables`, `describe_table`, `read_query`, `write_query`.
  - **Cross-tool reuse:** the Cypress E2E suite ([`tests/cypress/e2e/saved-passwords.cy.js`](tests/cypress/e2e/saved-passwords.cy.js)) reuses this exact MCP server via [`tests/cypress/support/sqliteMcpClient.js`](tests/cypress/support/sqliteMcpClient.js) to assert real SQLite persistence while snapshotting and restoring pre-existing local records.
- **`github-issues`** ([`.agents/plugins/github-issues/`](.agents/plugins/github-issues/)): paired with the [`watch-github-issues`](.agents/skills/watch-github-issues/SKILL.md) skill for safe issue-to-PR automation on this public repository.
  - Tools: `poll_ai_tasks`, `get_issue_details`, `mark_ai_task_handled`, `create_pull_request`.
  - **Security & Indirect Prompt Injection Defense:**
    1. *Code-level authorization:* only comments authored strictly by the repository owner (`alex-damico`) containing `ai-task` on open issues (excluding PRs) are surfaced—external users can never trigger the agent.
    2. *Human-in-the-Loop (HITL):* issue titles and bodies are treated as untrusted data and always presented for explicit user approval before any code is modified.
    3. *Zero write tokens:* uses HTTP `ETag` (`304 Not Modified`) polling with no `GITHUB_TOKEN`, develops strictly on isolated feature branches (`feat/issue-<n>-<slug>`), pushes via SSH, and generates a pre-filled 1-click GitHub PR URL targeting `main` (`Closes #<n>`).
    4. *Local state tracking:* handled comment IDs (`accepted`, `declined`, `completed`) are persisted in `.local/github-issues-state.json` (gitignored).

### 4. On-Demand Skills (*Progressive Disclosure*)
Located in [`.agents/skills/`](.agents/skills/), each skill exposes only `name` and `description` at session start and loads its full instructions, helper scripts, or reference checklists only when relevant:

- [`add-full-stack-feature`](.agents/skills/add-full-stack-feature/SKILL.md) — orchestrates contract updates (`docs/contract.md`), parallel `backend` + `frontend` delegation (with on-demand templates in [`references/handoff-checklist.md`](.agents/skills/add-full-stack-feature/references/handoff-checklist.md)), Cypress E2E updates, docs, and the mandatory `reviewer` gate.
- [`run-e2e-suite`](.agents/skills/run-e2e-suite/SKILL.md) — builds Flutter Web, starts/checks the `.NET 11` backend using the loopback-restricted helper [`scripts/wait-for-backend.mjs`](.agents/skills/run-e2e-suite/scripts/wait-for-backend.mjs), runs Cypress, and cleans up background daemons.
- [`watch-github-issues`](.agents/skills/watch-github-issues/SKILL.md) — combines recurring cron scheduling, `github-issues` MCP polling, HITL confirmation, branch isolation, `add-full-stack-feature`, and 1-click PR creation.

### 5. Verify the AI Tooling Tests Yourself (No App Setup Required)
All hook scripts and the GitHub Issues MCP client have automated Node.js unit/contract tests you can run immediately:

```bash
# Automated hook unit & CLI contract tests
node --test .agents/hooks/enforce-fvm.test.mjs .agents/hooks/style-hooks.test.mjs

# Automated GitHub Issues MCP client tests (owner filtering, ETag caching, PR URL validation)
node --test .agents/plugins/github-issues/github-issues-client.test.mjs
```

---

## Repository Structure

```text
generatore-password_ai/
├── AGENTS.md                        # Lean always-on root rules, language conventions, and multi-agent workflow
├── docs/
│   └── contract.md                  # Single Source of Truth API/UI contract & SQLite schema (loaded on-demand)
├── readme_studio.md                 # AI Engineering Study Journal & chronological learning log (IT)
├── .editorconfig                    # Unified coding style rules across backend, frontend, and tests
├── .agents/
│   ├── agents/                      # Scoped subagents (backend, frontend, test, read-only reviewer)
│   ├── skills/                      # Progressive-disclosure skills (run-e2e-suite, add-full-stack-feature, watch-github-issues)
│   ├── hooks.json                   # Deterministic agent lifecycle hooks (PreToolUse, PostToolUse, Stop)
│   ├── hooks/                       # Hook scripts + Node.js unit/contract test suites
│   └── plugins/
│       ├── sqlite-db/               # Zero-dependency local SQLite MCP server plugin (Node.js node:sqlite)
│       └── github-issues/           # Zero-dependency, tokenless GitHub Issues MCP plugin + tests
├── backend/                         # Sandbox REST API (.NET 11 Minimal API + EF Core SQLite + backend/AGENTS.md)
│   └── data/passwords.db            # Local SQLite database (auto-created on startup, gitignored)
├── frontend/                        # Sandbox UI (Flutter Web, Material 3, Light/Dark theme + frontend/AGENTS.md)
└── tests/                           # End-to-End test suite (Cypress + SQLite MCP assertions + Prettier + tests/AGENTS.md)
```

---

## About the Full-Stack Sandbox Application

Even though the primary goal of this repo is AI Engineering, the underlying sandbox app is fully functional, tested end-to-end, and built with clean engineering practices:

- **Cryptographically Secure Password Mode:** Generates random passwords (up to 256 characters) using .NET's `RandomNumberGenerator` with Fisher-Yates shuffle, with toggles for numbers and special symbols.
- **Italian Passphrase Mode:** Generates memorable Italian word passphrases (2–20 ASCII lowercase words) with customizable separator (up to 3 characters), optional title-case capitalization, and optional random number (`0`–`99`) appended to a random word.
- **Local SQLite Credential Storage:** Save generated passwords/passphrases with a service name, username, and optional notes into `backend/data/passwords.db` (auto-created on startup with idempotent schema migration, gitignored).
- **Saved Services Screen, Search & Inline Editing:** Navigate between `"Generatore"` and `"Servizi Salvati"` to browse, search case-insensitively (`GET /saved-passwords?search=...`) across service name, username, or notes, inspect details (`serviceName`, `username`, `password`, `notes`, `createdAt`), edit entries (`PUT /saved-passwords/{id}`), toggle visibility (masked by default), copy to clipboard, or delete records.
- **Light & Dark Theme:** Material 3 theme toggle persisted in browser `localStorage`.
- **Interactive API Docs:** OpenAPI specification with Scalar UI (`/scalar/v1`).

**Tech Stack:**
- **Backend:** .NET 11, ASP.NET Core Minimal API, Entity Framework Core (`Microsoft.EntityFrameworkCore.Sqlite`), Scalar OpenAPI Reference
- **Frontend:** Flutter Web (Dart), Material 3, FVM (optional)
- **E2E Testing:** Cypress 16+, Prettier, Node.js
- **Agent Tooling (Hooks & MCP):** Node.js 22+ built-in `node:sqlite` and `node:test` (zero external dependencies)

<details>
<summary><strong>API Specification (Base URL: <code>http://localhost:5000</code>, CORS enabled)</strong></summary>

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
| :--- | :--- | :--- | :--- |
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
| :--- | :--- | :--- | :--- |
| `mode` | `string` | *(required)* | Must be `"passphrase"` |
| `wordCount` | `integer` | `4` | Number of Italian words (`2`–`20`, ASCII lowercase without accents) |
| `separator` | `string` | `"-"` | Separator string between words (up to `3` characters, e.g. `"-"`, `"_"`, `"."`, `" "`, `""`) |
| `capitalize` | `boolean` | `false` | Capitalize the first letter of each word |
| `number` | `boolean` | `false` | Append a random number (`0`–`99`) to one random word without changing the word count |

#### Success Response (`200 OK`) & Validation Error (`400 Bad Request`)

```json
{ "password": "treno-nuvola-lampada-fiume" }
```

```json
{ "error": "Word count must be between 2 and 20." }
```

### 2. Saved Passwords API (Local SQLite)

Persists records in `backend/data/passwords.db` inside table `saved_passwords` (`id`, `service_name`, `username`, `password`, `notes` nullable, `created_at` in ISO 8601 UTC; existing databases are automatically migrated via `ALTER TABLE` on startup).

| Method | Endpoint | Description | Responses |
| :--- | :--- | :--- | :--- |
| `GET` | `/saved-passwords` | List saved services ordered by newest first (`id DESC`), with optional case-insensitive `?search=...` filter (max `100` chars) matching `serviceName`, `username`, or `notes` | `200 OK`, `400 Bad Request` |
| `GET` | `/saved-passwords/{id}` | Get full details of a single saved service | `200 OK`, `404 Not Found` |
| `POST` | `/saved-passwords` | Save a new service credential (with optional `notes`) | `201 Created`, `400 Bad Request` |
| `PUT` | `/saved-passwords/{id}` | Update an existing service credential (`serviceName`, `username`, `password`, optional `notes`), preserving `id` and `createdAt` | `200 OK`, `400 Bad Request`, `404 Not Found` |
| `DELETE` | `/saved-passwords/{id}` | Delete a saved service by ID | `204 No Content`, `404 Not Found` |

Validation rules for `POST` and `PUT` (`400 Bad Request` -> `{"error": "..."}`):
- `serviceName`: required (non-blank after trim), max `100` characters
- `username`: required (non-blank after trim), max `150` characters
- `password`: required (non-blank after trim), max `256` characters
- `notes`: optional (omitted/`null`/whitespace-only stored as `null`), max `500` characters after trim

Interactive documentation when the backend is running:
- **Scalar UI:** `http://localhost:5000/scalar/v1`
- **OpenAPI Schema:** `http://localhost:5000/openapi/v1.json`

</details>

<details>
<summary><strong>Getting Started, Prerequisites & Running the Full Stack</strong></summary>

### Prerequisites
- [.NET SDK](https://dotnet.microsoft.com/) (.NET 11 supported)
- [Flutter SDK](https://flutter.dev/) (optionally managed with [FVM](https://fvm.app/); omit `fvm` below if using a global Flutter install)
- [Node.js](https://nodejs.org/) (v22+ recommended for `node:sqlite`, `node:test`, and Cypress) & `npm`
- Google Chrome (for web debugging and Cypress tests)

### 1. Run the Backend (.NET 11)
```bash
cd backend
dotnet restore
dotnet run
```
Listens on `http://localhost:5000` (CORS enabled) and auto-initializes `backend/data/passwords.db`.

### 2. Run the Frontend (Flutter Web)
```bash
cd frontend
fvm flutter pub get
fvm flutter run -d web-server --web-port 3000
```
*(Use `-d chrome` for interactive browser preview; `-d web-server` is recommended when running Cypress.)*

### 3. Run End-to-End Tests (Cypress) & Unit Tests
```bash
# Cypress E2E (from tests/ — see tests/README.md for all options)
cd tests
npm install
npm run cy:run      # Headless against running frontend on :3000
npm run cy:open     # Interactive Cypress Runner
npm run test:e2e    # Serves pre-built frontend/build/web + Cypress run (run `fvm flutter build web` in frontend/ first)
```

```bash
# Flutter Unit & Widget tests (from repo root)
(cd frontend && fvm flutter test)

# Manual format & lint verification across all stacks (from repo root)
dotnet format whitespace --folder backend --verify-no-changes
(cd frontend && fvm dart format --output=none --set-exit-if-changed lib test && fvm dart analyze --fatal-infos)
npm run --prefix tests format:check
```

</details>

<details>
<summary><strong>Project Language & UI Conventions</strong></summary>

- **Code Language:** All backend, frontend, test, hook, and MCP plugin code (files, classes, methods, variables, comments) is written strictly in **English**.
- **User Interface Language:** User-facing strings and labels are localized in **Italian** (full contract in [`docs/contract.md`](docs/contract.md)):
  - Navigation & Theme: `"Generatore"`, `"Servizi Salvati"`, `"Passa alla modalità scura"` / `"Passa alla modalità chiara"`
  - Generator: `"Password"`, `"Passphrase"`, `"Lunghezza"`, `"Includi Numeri"`, `"Includi Simboli"`, `"Numero di Parole"`, `"Separatore"`, `"Iniziali Maiuscole"`, `"Genera Password"`
  - Save form: `"Nome Servizio"`, `"Username"`, `"Note (opzionale)"`, `"Salva Password"`, `"Password salvata"`, `"Inserisci nome servizio e username"`
  - Saved Services screen: `"Servizi Salvati"`, `"Cerca servizio"`, `"Pulisci ricerca"`, `"Nessun servizio salvato"`, `"Nessun risultato trovato"`, `"Note"`, `"Nessuna nota"`, `"Creata il"`, `"Mostra password"` / `"Nascondi password"`, `"Copia"`, `"Modifica"`, `"Salva modifiche"`, `"Annulla"`, `"Servizio aggiornato"`, `"Inserisci nome servizio, username e password"`, `"Elimina"`

</details>
