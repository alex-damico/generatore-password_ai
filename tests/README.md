# Password Generator - End-to-End Test Suite

This directory contains the End-to-End (E2E) test suite for the **Password Generator** web application, built with **Cypress.js** and configured specifically for **Flutter Web**.

---

## Architecture & Project Conventions

All code and tests are written in **English**, while end-user UI labels and strings strictly follow the **Italian** specifications defined in `docs/contract.md`:

- **Navigation:** `"Generatore"`, `"Servizi Salvati"`
- **Mode Selector:** `"Password"` / `"Passphrase"`
- **Checkbox Numbers:** `"Includi Numeri"`
- **Checkbox Symbols:** `"Includi Simboli"`
- **Input Field Length:** `"Lunghezza"`
- **Input Field Word Count:** `"Numero di Parole"`
- **Input Field Separator:** `"Separatore"`
- **Checkbox Capitalize:** `"Iniziali Maiuscole"`
- **Button Generate Password:** `"Genera Password"`
- **Button Copy Password:** `"Copia password"`
- **SnackBar Confirmation:** `"Password copiata negli appunti!"`
- **Save Password Form:** `"Nome Servizio"`, `"Username"`, `"Note (opzionale)"`, `"Salva Password"`, `"Password salvata"`, `"Inserisci nome servizio e username"`
- **Saved Services Screen:** `"Servizi Salvati"`, `"Cerca servizio"`, `"Pulisci ricerca"`, `"Nessun servizio salvato"`, `"Nessun risultato trovato"`, `"Nome Servizio"`, `"Username"`, `"Password"`, `"Note"`, `"Nessuna nota"`, `"Note (opzionale)"`, `"Creata il"`, `"Mostra password"`, `"Nascondi password"`, `"Copia"`, `"Modifica"`, `"Salva modifiche"`, `"Annulla"`, `"Servizio aggiornato"`, `"Inserisci nome servizio, username e password"`, `"Elimina"`

### Flutter Web Semantics & Accessibility

Flutter Web compiles UI onto a CanvasKit / WebGL canvas. In order for browser automation tools like Cypress to find and interact with form fields, buttons, and text, Flutter exposes an accessibility semantics tree in the DOM.

A dedicated Cypress custom command (`cy.enableFlutterAccessibility()`) activates this mode at the beginning of tests by clicking `flt-semantics-placeholder`, ensuring that semantic elements (`role="button"`, `role="checkbox"`, and labeled inputs/textareas such as `"Lunghezza"`, `"Numero di Parole"`, `"Separatore"`, `"Nome Servizio"`, `"Username"`, `"Note (opzionale)"`, and `"Cerca servizio"`) are ready in the DOM.

### SQLite Database Verification via MCP (`sqlite-db`)

To verify that data saved, updated, or deleted through the Flutter Web UI is persisted accurately in SQLite (`backend/data/passwords.db`), Cypress Node tasks in `cypress.config.js` communicate directly with the project's local MCP server (`.agents/plugins/sqlite-db/server.mjs`) via JSON-RPC 2.0 over stdio (`cypress/support/sqliteMcpClient.js`).

Exposed Cypress commands backed by MCP tasks:

- `cy.mcpListTools()` — verifies the MCP handshake and exposed tools
- `cy.mcpListTables()` — invokes `list_tables`
- `cy.mcpDescribeTable(tableName)` — invokes `describe_table`
- `cy.mcpReadQuery(query)` — invokes `read_query`
- `cy.mcpWriteQuery(query)` — invokes `write_query`

Before running `saved-passwords.cy.js`, any pre-existing records in `saved_passwords` are snapshotted via MCP and restored in the `after` hook so local user data is preserved.

---

## Directory Structure

```
tests/
├── cypress/
│   ├── e2e/
│   │   ├── password-generator.cy.js    # Password mode E2E tests
│   │   ├── passphrase-generator.cy.js  # Passphrase mode & mode-switching E2E tests
│   │   └── saved-passwords.cy.js       # Save Password, Saved Services UI & SQLite MCP E2E tests
│   └── support/
│       ├── commands.js                 # Custom Cypress commands for Flutter Web & MCP
│       ├── sqliteMcpClient.js          # JSON-RPC 2.0 stdio client for the sqlite-db MCP server
│       └── e2e.js                      # Global configuration and hooks
├── cypress.config.js                   # Cypress configuration & MCP Node tasks
├── package.json                        # Dependencies and test runner scripts
└── README.md                           # Documentation
```

---

## Test Scenarios Covered

### Password Mode (`password-generator.cy.js`)

1. **Custom Length with Numbers and Symbols:**
   - Selects `"Includi Numeri"` and `"Includi Simboli"`, types `20` into `"Lunghezza"`, and clicks `"Genera Password"`.
   - Asserts API request payload (`{ mode: "password", length: 20, number: true, symbol: true }`), generated password constraints, screen display/clipboard copy, and the `"Password copiata negli appunti!"` SnackBar.
2. **Default 16-character Generation:**
   - Verifies `"Copia password"` is hidden before generation and default checkbox states (`"Includi Numeri"` and `"Includi Simboli"` checked).
   - Generates default 16-character password and validates screen update.
3. **Numbers Only (Symbols Excluded):**
   - Unchecks `"Includi Simboli"` and validates digits without symbols.
4. **Symbols Only (Numbers Excluded):**
   - Unchecks `"Includi Numeri"` and validates symbols without digits.
5. **Letters Only (Numbers and Symbols Excluded):**
   - Unchecks both `"Includi Numeri"` and `"Includi Simboli"` and validates ASCII letters only.
6. **Consecutive Screen Updates:**
   - Generates two passwords in a row and verifies the displayed value on screen updates.
7. **Validation Error (`length > 256`):**
   - Enters `300` into `"Lunghezza"`, asserts the `400 Bad Request` error message (`"Length must not exceed 256."`) is shown in the UI, then fixes length to `16` and verifies the error disappears.

### Passphrase Mode & Mode Switching (`passphrase-generator.cy.js`)

1. **Default Passphrase Generation:**
   - Switches to `"Passphrase"`, verifies default states (`"Iniziali Maiuscole"` and `"Includi Numeri"` unchecked), generates a default 4-word lowercase hyphen-separated Italian passphrase, copies it, and verifies the confirmation SnackBar.
2. **Custom Word Count & Custom Separator:**
   - Sets `"Numero di Parole"` to `6` and `"Separatore"` to `"_"` and verifies exact word count and lowercase ASCII format.
3. **Empty & Multi-character Separators:**
   - Tests empty separator (`""`) with `"Iniziali Maiuscole"` and a 3-character separator (`" - "`).
4. **Capitalized Initials (`"Iniziali Maiuscole"`):**
   - Verifies every generated word starts with an uppercase ASCII letter followed by lowercase letters.
5. **Appended Number (`"Includi Numeri"`):**
   - Verifies word count stays unchanged and exactly one word has a trailing number in `0`–`99`.
6. **Combined Options & Consecutive Screen Updates:**
   - Combines custom word count, custom separator, `"Iniziali Maiuscole"`, and `"Includi Numeri"`, and verifies consecutive clicks update the displayed passphrase on screen.
7. **UI Validation Errors:**
   - Verifies UI error banners for `"Numero di Parole"` `< 2` (`1`), `> 20` (`21`), and `"Separatore"` longer than 3 characters (`"----"`), plus error clearing on valid generation.
8. **Mode Switching & Independent State Preservation:**
   - Verifies switching between `"Passphrase"` and `"Password"` clears validation errors, keeps mode-specific inputs and `"Includi Numeri"` checkbox states independent, and updates the displayed result on screen.

### Saved Passwords & SQLite MCP Verification (`saved-passwords.cy.js`)

1. **MCP Server Handshake, Schema & Empty State:**
   - Verifies the `sqlite-db` MCP server exposes `list_tables`, `describe_table`, `read_query`, and `write_query`, confirms `saved_passwords` matches the `docs/contract.md` schema (including nullable `notes TEXT`), and validates `"Nessun servizio salvato"` in `"Servizi Salvati"` when the table is empty.
2. **UI Save Validation & Zero Spurious DB Writes:**
   - Tests missing `"Nome Servizio"`, missing `"Username"`, both empty (`"Inserisci nome servizio e username"`), and saving before generating a password (`"Genera prima una password da salvare."`), confirming via MCP `read_query` that no rows are written.
3. **Save Generated Password without Notes + MCP Persistence & `"Nessuna nota"` Check:**
   - Generates a Password, fills `"Nome Servizio"` and `"Username"` (with outer whitespace to verify trimming) while leaving `"Note (opzionale)"` empty, clicks `"Salva Password"`, asserts `"Password salvata"`, cleared inputs, `201 Created` with `notes: null`, exact SQLite row verification (`id`, `service_name`, `username`, `password`, `notes = NULL`, ISO 8601 UTC `created_at`) via MCP, and `"Note"` -> `"Nessuna nota"` in the `"Servizi Salvati"` detail view.
4. **Save Generated Password with Optional Notes (`"Note (opzionale)"`) + Reset & Detail Verification:**
   - Fills `"Note (opzionale)"` with outer whitespace, clicks `"Salva Password"`, asserts `201 Created` with trimmed `notes`, `"Password salvata"`, reset of `"Note (opzionale)"` (along with `"Nome Servizio"` and `"Username"`), exact SQLite persistence via MCP, and display of the trimmed note under `"Note"` in `"Servizi Salvati"` detail (without `"Nessuna nota"`).
5. **Save Generated Passphrase + MCP Persistence Check:**
   - Generates a customized Italian Passphrase, saves it via UI, and verifies the exact passphrase row (including `notes = NULL`) in SQLite via MCP.
6. **List Ordering (`id DESC`), Detail View, Reveal/Hide, Copy & Collapse:**
   - Saves two services, navigates to `"Servizi Salvati"`, verifies `GET /saved-passwords` reverse-chronological ordering matches MCP `read_query`, opens detail (`GET /saved-passwords/{id}`), validates `"Nome Servizio"`, `"Username"`, `"Password"`, `"Note"` (`"Nessuna nota"`), `"Creata il"`, default masked password (`"••••••••••••"`), `"Mostra password"` / `"Nascondi password"` toggle, `"Copia"` clipboard copy + SnackBar, collapse, and navigation back to `"Generatore"`.
7. **Delete Services & MCP Removal Verification:**
   - Deletes services via `"Elimina"` (`DELETE /saved-passwords/{id}` -> `204 No Content`), verifies `"Servizio eliminato."`, removal from SQLite via MCP `read_query`, and transition back to `"Nessun servizio salvato"` when the last item is deleted.
8. **Persistence Across Full Page Reload:**
   - Reloads the Flutter Web application, navigates to `"Servizi Salvati"`, reveals the saved password, and confirms consistency with SQLite via MCP.
9. **Backend Validation Error (`400 Bad Request` for `serviceName > 100` chars):**
   - Attempts to save a `serviceName` exceeding 100 characters, asserts the backend error banner is shown in UI, and verifies via MCP that nothing was written to SQLite.
10. **Backend Validation Error (`400 Bad Request` for `notes > 500` chars on Create & Edit):**
    - Attempts to save > 500 characters in `"Note (opzionale)"` on `"Generatore"`, asserts `POST /saved-passwords` returns `400 Bad Request` with `"Notes must not exceed 500 characters."` shown in UI and zero rows in SQLite via MCP.
    - Saves a valid note and attempts to update `"Note (opzionale)"` to > 500 characters via `"Modifica"`, asserting `PUT /saved-passwords/{id}` returns `400 Bad Request` with `"Notes must not exceed 500 characters."` while keeping the SQLite row unchanged.
11. **Search by Service Name & Username + Clear Search (`"Pulisci ricerca"`):**
    - Saves two distinct services, verifies `"Pulisci ricerca"` is hidden while `"Cerca servizio"` is empty, filters with partial case-insensitive queries matching `serviceName` and `username` (`GET /saved-passwords?search=...`), opens the filtered service detail (`GET /saved-passwords/{id}`), reveals the password, and resets the list with `"Pulisci ricerca"` (`GET /saved-passwords` without `search`).
12. **Search by Notes (`"Cerca servizio"`):**
    - Saves two services with distinct notes containing tokens absent from `serviceName` and `username`, searches with a case-insensitive query matching only `notes` (`GET /saved-passwords?search=...`), verifies only the matching service is displayed and shows the expected note under `"Note"`, switches search to the second service's notes, and resets with `"Pulisci ricerca"`.
13. **No Search Results & SQL `LIKE` Wildcard Escaping (`%`, `_`):**
    - Searches an unmatched query and verifies `"Nessun risultato trovato"` is shown (and not `"Nessun servizio salvato"`), then searches `"%"` and `"_"` to confirm SQL `LIKE` wildcards are escaped and do not return all records, and finally resets via `"Pulisci ricerca"`.
14. **Search Validation Error (`400 Bad Request` when `search` > 100 chars) & Recovery:**
    - Enters a 101-character query into `"Cerca servizio"`, asserts `GET /saved-passwords?search=...` returns `400 Bad Request` and displays `"Search query must not exceed 100 characters."` in UI, then clicks `"Pulisci ricerca"` to verify the error clears and the full list reloads.
15. **Edit Saved Service (`"Modifica"`), Validation, Cancel Flow & SQLite MCP Verification:**
    - Opens an existing service detail in `"Servizi Salvati"`, verifies `"Modifica"` alongside `"Mostra password"`, `"Copia"`, and `"Elimina"`, enters edit mode and confirms `"Nome Servizio"`, `"Username"`, `"Password"`, and `"Note (opzionale)"` (empty when `null`) are pre-filled with the current values.
    - Verifies client-side validation error `"Inserisci nome servizio, username e password"` when any required field is cleared (confirming zero writes in SQLite via MCP).
    - Modifies fields and clicks `"Annulla"` to confirm the edit form closes without altering the displayed values or saved password.
    - Re-enters `"Modifica"`, updates `"Nome Servizio"`, `"Username"`, and `"Password"`, clicks `"Salva modifiche"`, asserts `PUT /saved-passwords/{id}` returns `200 OK` preserving `id`, `notes: null`, and `createdAt`, verifies `"Servizio aggiornato"`, reveals the updated password via `"Mostra password"`, and verifies the updated row and unchanged `created_at` in SQLite via MCP `read_query`.
16. **Edit Optional Notes Lifecycle (`"Modifica"` -> `"Note (opzionale)"` -> `"Salva modifiche"`):**
    - Starts from a service with `notes = null`, confirms `"Note (opzionale)"` is empty, adds a trimmed note via `PUT /saved-passwords/{id}`, and verifies UI detail and SQLite MCP persistence.
    - Re-opens `"Modifica"`, confirms `"Note (opzionale)"` is pre-filled with the current note, verifies `"Annulla"` discards draft edits, updates the note via `PUT`, and verifies UI and SQLite MCP.
    - Clears `"Note (opzionale)"` and saves, asserting `PUT` sends/returns `notes: null`, detail view reverts to `"Note"` -> `"Nessuna nota"`, and SQLite stores `notes = NULL` via MCP.
17. **Edit Backend Error Handling (`400 Bad Request` & `404 Not Found`):**
    - Submits an oversized `"Nome Servizio"` (> 100 chars) from the edit form, asserts `PUT /saved-passwords/{id}` returns `400 Bad Request` with `"Service name must not exceed 100 characters."` shown in UI while leaving SQLite untouched.
    - Removes the backing SQLite row via MCP and submits valid changes from the edit form to verify `PUT /saved-passwords/{id}` returns `404 Not Found`, displays `"Saved password with id <id> was not found."` in UI, and inserts no spurious rows.

---

## Prerequisites

1. **Backend Running:**
   The .NET API backend must be running on port `5000`:

   ```bash
   dotnet run --project ../backend
   ```

2. **Frontend Built:**
   The Flutter web bundle should be compiled (use `fvm flutter` if `fvm` is installed in your `PATH`, or run `flutter` directly otherwise):

   ```bash
   cd ../frontend && fvm flutter build web
   # Or, if fvm is not installed in your environment:
   cd ../frontend && flutter build web
   ```

---

## Running the Tests

From the `tests/` directory:

### Run automated E2E tests (starts frontend and runs Cypress)

```bash
npm run test:e2e
```

### Run Cypress headless against an already running frontend

If the frontend is already running on `http://localhost:3000`:

```bash
npm run cy:run
```

### Open Cypress Interactive Test Runner

```bash
npm run cy:open
```

### Custom Frontend URL / Port

You can override the target URL using the `CYPRESS_BASE_URL` environment variable:

```bash
CYPRESS_BASE_URL=http://localhost:8080 npm run cy:run
```
