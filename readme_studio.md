# Diario di Studio AI — Generatore Password

Appunti pratici sugli strumenti e sui pattern di sviluppo assistito da AI (Antigravity) applicati in questo repository.  
Questo file viene aggiornato progressivamente ogni volta che affrontiamo un nuovo argomento.

---

## Panoramica delle Personalizzazioni AI

| Strumento | Percorso nel progetto | Quando si attiva | A cosa serve in sintesi |
| :--- | :--- | :--- | :--- |
| **Rules** | `AGENTS.md` + `*/AGENTS.md` + `docs/contract.md` | Sempre (root snella) + gerarchico/on-demand | Definire vincoli fissi nella root, regole di stack locali e contratto condiviso on-demand |
| **Subagenti** | `.agents/agents/<nome>/agent.md` | Su delega del coordinatore | Isolare ruoli specializzati con perimetro, istruzioni e tool separati |
| **Hooks** | `.agents/hooks.json` + `.agents/hooks/` | Automatico sugli eventi del ciclo di vita | Applicare controlli e automazioni **deterministiche** (script) prima/dopo i tool o a fine turno |
| **MCP & Plugin** | `.agents/plugins/<nome>/` | Quando l'agente chiama un tool esterno | Collegare l'agente a sistemi esterni (DB, API, servizi) tramite pacchetti portabili |
| **Skills** | `.agents/skills/<nome>/SKILL.md` | **On-demand** (*progressive disclosure*) | Insegnare procedure multi-step / runbook caricati solo quando servono |

---

## 1. Rules (`AGENTS.md` / `GEMINI.md`)

### A cosa servono
Le **Rules** sono istruzioni persistenti che l'agente carica automaticamente per sapere come lavorare nel progetto senza doverlo ripetere ad ogni conversazione.

- **Scoperta gerarchica:** l'agente risale dalla directory corrente fino alla root del repository caricando `AGENTS.md` / `GEMINI.md` (e deduplicandoli se trovati più volte).
- **Sempre attive:** ideali per vincoli che devono valere *sempre*, ma vanno tenute concise per non sprecare finestra di contesto (esistono limiti per file e un budget dedicato alle regole).

### Come sono usate in questo progetto
Le regole sono organizzate secondo un'architettura di **Context Engineering a 3 livelli** (dopo il refactoring del 2026-12-31):
1. **Root snella (`AGENTS.md`, *always-on*, ~2,8 KB):** contiene solo le regole sempre valide (struttura cartelle, lingua codice EN / UI IT, workflow multi-agente + gate `reviewer`, aggiornamento di `readme_studio.md`) e il **puntatore obbligatorio** a `docs/contract.md`.
2. **Contratto unico on-demand (`docs/contract.md`, *Single Source of Truth*, ~7,1 KB):** contiene il contratto API REST completo, lo schema SQLite e tutte le etichette UI italiane. Viene letto solo quando si lavora su codice, test o review — e **si aggiorna un solo file** a ogni nuova feature, evitando duplicazioni e *contract drift*.
3. **Regole gerarchiche stabili per stack (`backend/AGENTS.md`, `frontend/AGENTS.md`, `tests/AGENTS.md`, ~1,2 KB ciascuno):** contengono solo le convenzioni tecniche specifiche di ciascuno stack (EF Core/CORS, `fvm`/Flutter Web, Cypress/SQLite MCP), che non cambiano ad ogni nuova feature. Si attivano automaticamente se una sessione parte in quella sottocartella (walk-up dalla `CWD` alla root) e sono referenziate esplicitamente dai rispettivi subagenti quando si opera dalla root.

---

## 2. Subagenti (`.agents/agents/`)

### A cosa servono
I **Subagenti** sono agenti specializzati che il coordinatore può invocare per delegare parti del lavoro in un contesto separato.

Vantaggi principali:
- **Separazione delle responsabilità:** ogni agente lavora solo sul proprio perimetro senza sporcare altre aree.
- **Principio del minimo privilegio:** nel frontmatter YAML (`tools:`) si limitano gli strumenti disponibili (ad esempio un revisore in sola lettura senza tool di scrittura).
- **Contesto pulito:** le ricerche o modifiche di un dominio non appesantiscono la conversazione principale.

### Come sono usati in questo progetto
In `.agents/agents/` sono definiti 4 subagenti, tutti con `commandExecutionPolicy: sandbox`:

| Subagente | File | Perimetro | Tool concessi |
| :--- | :--- | :--- | :--- |
| **`backend`** | `.agents/agents/backend/agent.md` | Solo `/backend` (.NET 11 + SQLite) | `read_file`, `write_file`, `edit_file`, `run_command` |
| **`frontend`** | `.agents/agents/frontend/agent.md` | Solo `/frontend` (Flutter Web, `fvm` opzionale) | `read_file`, `write_file`, `edit_file`, `run_command` |
| **`test`** | `.agents/agents/test/agent.md` | Solo `/tests` (Cypress E2E su UI reale) | `read_file`, `write_file`, `edit_file`, `run_command` |
| **`reviewer`** | `.agents/agents/reviewer/agent.md` | Tutto il repo in **sola lettura** | `read_file`, `run_command` |

**Pattern Gate di Revisione (`reviewer`):**
Prima di chiudere un task o fare commit, `reviewer` verifica contratto `docs/contract.md`, regole `AGENTS.md`, edge case, sicurezza, perimetro e test, emettendo un verdetto `APPROVE` oppure `REQUEST_CHANGES` (con finding `[BLOCKER]`, `[WARNING]`, `[SUGGESTION]`). Se c'è almeno un `[BLOCKER]`, si riassegna il fix all'agente proprietario e si ripete la review fino ad `APPROVE`.

---

## 3. Hooks (`.agents/hooks.json` e `.agents/hooks/`)

### A cosa servono
Gli **Hooks** sono script eseguiti automaticamente in punti precisi del ciclo di vita dell'agente.  
La differenza chiave rispetto alle **Rules**:
- Una **Rule** è un'istruzione al modello (potrebbe occasionalmente dimenticarla).
- Un **Hook** è codice **deterministico**: gira sempre quando scatta l'evento configurato.

Eventi principali usati qui:
- **`PreToolUse`**: intercetta una chiamata a tool *prima* che venga eseguita (può bloccarla o riscrivere i parametri).
- **`PostToolUse`**: gira subito *dopo* una chiamata a tool (es. formattare il file appena modificato).
- **`Stop`**: gira quando l'agente sta per concludere il turno (può verificare qualità/stile e chiedere di continuare se restano errori).

### Come sono usati in questo progetto
Configurati in `.agents/hooks.json`:

1. **`fvm-enforce` (`PreToolUse` su `run_command`):**  
   Script `.agents/hooks/enforce-fvm.mjs` — riscrive automaticamente i comandi `flutter` / `dart` nudi in `fvm flutter` / `fvm dart` quando `fvm` è installato nel `PATH`.
2. **`style-format-on-edit` (`PostToolUse` su `edit_file|write_file`):**  
   Script `.agents/hooks/format-on-edit.mjs` — formatta automaticamente i file modificati in base allo stack (`dotnet format whitespace` per `.cs`, `fvm dart format` / `dart format` per `.dart`, Prettier per `/tests`).
3. **`style-check-on-stop` (`Stop`):**  
   Script `.agents/hooks/check-style-on-stop.mjs` — controlla i file modificati (`git status -z`) verificando formattazione su tutti gli stack e `dart analyze --fatal-infos` sul frontend prima di chiudere il turno.

**Buone pratiche adottate:**
- **Degradazione sicura & opt-out locale:** `DISABLE_FVM_HOOK=1` e `DISABLE_STYLE_HOOK=1` permettono di disattivare gli hook localmente senza toccare file tracciati in Git.
- **Test automatici sugli hook:** testati con `node --test .agents/hooks/enforce-fvm.test.mjs .agents/hooks/style-hooks.test.mjs`.

---

## 4. MCP Server e Plugin (`.agents/plugins/`)

### A cosa servono
- **MCP (Model Context Protocol):** è uno standard aperto per esporre *tool* e *risorse* esterni all'agente (database, API aziendali, servizi cloud, file locali strutturati) in modo uniforme e sicuro.
- **Plugin:** è un pacchetto portabile (con `plugin.json`) che raggruppa configurazioni MCP (ed eventualmente skill o regole) dentro il repository, così chiunque cloni il progetto ha subito gli stessi strumenti.

### Come sono usati in questo progetto
Nel repository sono presenti **2 plugin MCP** in Node.js 22+ (zero dipendenze esterne):

1. **`sqlite-db`** (`.agents/plugins/sqlite-db/` — `plugin.json`, `mcp_config.json`, `server.mjs`): collegato al database locale `backend/data/passwords.db` tramite `node:sqlite`.
   - Tool MCP esposti: `list_tables`, `describe_table`, `read_query`, `write_query`.
   - Lo stesso server MCP viene riutilizzato dai test Cypress (`tests/cypress/support/sqliteMcpClient.js`) per verificare la persistenza reale su SQLite preservando e ripristinando eventuali dati preesistenti.
2. **`github-issues`** (`.agents/plugins/github-issues/` — `plugin.json`, `mcp_config.json`, `server.mjs`, `github-issues-client.mjs`): monitora le issue aperte del repository pubblico `alex-damico/generatore-password_ai` **senza alcun `GITHUB_TOKEN`**, con caching HTTP ETag (`304 Not Modified`) e stato locale in `.local/github-issues-state.json` (gitignored).
   - Tool MCP esposti: `poll_ai_tasks`, `get_issue_details`, `mark_ai_task_handled`, `create_pull_request`.
   - **Sicurezza (repo pubblico, principio del minimo privilegio):** accetta *solo* commenti il cui autore è `alex-damico` contenenti `ai-task`, scarta PR/issue chiuse/estranei, non usa credenziali API e prepara la Pull Request verso `main` tramite link precompilato 1-click (`Closes #<n>`) dopo il push del branch via SSH.

---

## 5. Skills (`.agents/skills/<nome>/SKILL.md`)

### A cosa servono
Le **Skills** sono "manuali operativi" modulari (runbook) che insegnano all'agente procedure multi-step specifiche e ripetibili.

Il loro punto di forza è il **caricamento progressivo (*progressive disclosure*)**:
- All'inizio della sessione l'agente vede **solo** `name` e `description` (dal frontmatter YAML di `SKILL.md`).
- Solo quando la richiesta dell'utente corrisponde a quel compito, l'agente legge il contenuto completo di `SKILL.md` ed eventuali file di supporto.
- In questo modo puoi avere molte procedure dettagliate nel progetto **senza appesantire il contesto** ad ogni chat.

### Struttura standard di una Skill
```text
.agents/skills/<nome-skill>/
├── SKILL.md       # Obbligatorio: frontmatter (name, description) + istruzioni step-by-step
├── scripts/       # Opzionale: script helper eseguibili
├── references/    # Opzionale: documentazione estesa letta solo se serve
├── examples/      # Opzionale: esempi di riferimento
└── resources/     # Opzionale: template o asset
```

### Come sono usate in questo progetto
In `.agents/skills/` sono state create **3 skill di progetto**, che applicano concretamente le best practice principali (script helper in `scripts/`, caricamento progressivo tramite `references/` e composizione tra skill + MCP + cron):

1. **`run-e2e-suite`** (`.agents/skills/run-e2e-suite/`):
   - `SKILL.md`: guida l'agente passo passo nella build Flutter Web (`fvm` se presente, altrimenti `flutter`), verifica/avvio del backend .NET 11 su `:5000`, esecuzione della suite Cypress (`npm run --prefix tests test:e2e` o singolo spec) e pulizia finale obbligatoria dei daemon.
   - `scripts/wait-for-backend.mjs`: esempio di **executable helper** (Node.js zero dipendenze) che fa polling su `http://localhost:5000/saved-passwords` accettando solo host loopback (`localhost`, `127.0.0.1`, `[::1]`).
2. **`add-full-stack-feature`** (`.agents/skills/add-full-stack-feature/`):
   - `SKILL.md`: orchestra il flusso end-to-end completo (`docs/contract.md` -> delega parallela `backend` + `frontend` -> test E2E `test` -> aggiornamento documentazione -> gate obbligatorio `reviewer` fino ad `APPROVE`).
   - `references/handoff-checklist.md`: esempio di **progressive disclosure** — i template di delega per i 4 subagenti stanno in `references/` e vengono letti solo quando il coordinatore sta effettivamente orchestrando una feature, tenendo snello `SKILL.md`.
3. **`watch-github-issues`** (`.agents/skills/watch-github-issues/`):
   - `SKILL.md`: combina il tool nativo `schedule` (polling cron ricorrente) con il server MCP `github-issues`, chiede conferma esplicita all'utente (*Human-in-the-Loop*), crea un branch isolato `feat/issue-<n>-<slug>`, invoca `add-full-stack-feature`, pusha il branch via SSH e genera il link PR verso `main` (`create_pull_request` con `Closes #<n>`).

### Esempi di prompt per avviare le skill
Le skill si attivano in **linguaggio naturale** (quando la richiesta corrisponde alla `description` nel frontmatter di `SKILL.md`) oppure **richiamandole esplicitamente per nome**.

- **`run-e2e-suite`** (verifica full-stack e test Cypress):
  - `"Esegui tutta la suite di test E2E Cypress"`
  - `"Esegui solo lo spec Cypress saved-passwords.cy.js"`
  - `"Usa la skill run-e2e-suite per verificare backend, frontend e persistenza SQLite"`
- **`add-full-stack-feature`** (nuova funzionalità completa backend + frontend + E2E + review):
  - `"Aggiungi un campo note opzionale ai servizi salvati (backend, frontend e test E2E)"`
  - `"Usa la skill add-full-stack-feature per aggiungere la modifica (PUT) di una password salvata"`
- **`watch-github-issues`** (polling delle issue approvate da `alex-damico` con `ai-task`):
  - *Prerequisito consigliato in `agy`:* se il server MCP `github-issues` non è già attivo nella sessione, abilitalo prima con `/mcp` (seleziona `github-issues` → **Enable** / **Restart**).
  - `"Attiva il polling delle issue GitHub"` *(default: controllo immediato + cron ogni 2 minuti)*
  - `"Attiva il polling delle issue GitHub ogni 5 minuti"`
  - `"Controlla se ci sono nuove issue GitHub con commento ai-task"`
  - `"Ferma il polling delle issue GitHub"` *(termina il cron `schedule` attivo)*

---

## 6. Guida rapida: quando usare cosa?

- *"Voglio che l'agente rispetti sempre queste convenzioni globali/locali"* -> **Rule** (`AGENTS.md` snello nella root + `*/AGENTS.md` per stack), con **contratto condiviso on-demand** in `docs/contract.md` puntato dalla root.
- *"Voglio forzare deterministicamente un controllo/formattazione ogni volta che succede X"* -> **Hook** (`.agents/hooks.json`).
- *"Voglio un ruolo isolato che operi solo su una cartella o in sola lettura"* -> **Subagente** (`.agents/agents/`).
- *"Voglio dare all'agente accesso diretto a un DB o strumento esterno"* -> **MCP / Plugin** (`.agents/plugins/`).
- *"Voglio insegnare una procedura multi-step complessa da caricare solo quando serve"* -> **Skill** (`.agents/skills/`).

### Pattern "Defense in Depth" & Portabilità Team-Safe (Rules/Skills + Hooks)
Anche se esiste un **Hook** deterministico (come `fvm-enforce` in `.agents/hooks/enforce-fvm.mjs` che riscrive `flutter`/`dart` in `fvm flutter`/`fvm dart` quando `fvm` è nel `PATH`), resta buona pratica documentare la convenzione anche in **Rules** e **Skills**, ma in forma **portabile**:
- **L'hook è la cintura di sicurezza, non la documentazione:** protegge dagli errori dell'agente durante `run_command` sulle macchine con `fvm`, ma può essere disattivato localmente (`DISABLE_FVM_HOOK=1`) o non esistere in altri client/terminali manuali.
- **Copertura oltre `run_command`:** un hook su `run_command` non corregge comandi scritti dentro script CI, file di configurazione o risposte testuali all'utente; istruire il modello nelle Rules/Skills mantiene coerenza ovunque.
- **Fallback esplicito (Team-Safe):** scrivere *"usa `fvm` se disponibile nel `PATH`, altrimenti `flutter`/`dart`"* invece di *"usa sempre `fvm`"* allinea Rules/Skills al comportamento reale degli hook (`enforce-fvm.mjs` e `style-utils.mjs`), evitando errori `fvm: command not found` per chi clona il progetto con un'installazione globale di Flutter senza FVM.

### Pattern "Context Engineering": Root Snella + Pointer Pattern + Hierarchical Rules
Inserire tutto il contratto applicativo nella root `AGENTS.md` funziona bene su progetti piccoli, ma cresce linearmente a ogni feature e presenta due limiti concreti in Antigravity:
- **Costi di contesto fissi ad ogni turno:** anche nelle conversazioni esplorative o di studio, il modello paga ad ogni turno l'intero testo del contratto.
- **Limiti tecnici delle Rules:** Antigravity applica un cap di **24 KB (24.000 byte)** per singolo file di regole (oltre il quale il file viene troncato) e un **budget aggregato di 20.000 token** per le regole *always-on* (oltre il quale le regole vengono declassate a puntatori di file).

**Perché NON spezzare il contratto in 3 file?**  
Duplicare il contratto API/UI dentro `/backend`, `/frontend` e `/tests` costringerebbe ad aggiornare 3 file a ogni feature aumentando il rischio di *contract drift*. La soluzione corretta separa le informazioni per **frequenza d'uso** e **stabilità**:

| File | Caricamento | Frequenza di modifica | Dimensione nel progetto |
| :--- | :--- | :--- | :--- |
| `AGENTS.md` (root) | **Always-on** (ogni turno) | Raramente | **2.845 byte** *(prima: 9.511 byte → **-70%**)* |
| `docs/contract.md` | **On-demand** (*Pointer Pattern*) | Ad ogni nuova feature (**1 solo file**) | **7.141 byte** |
| `backend/AGENTS.md`, `frontend/AGENTS.md`, `tests/AGENTS.md` | **Gerarchico** (walk-up da `CWD`) o letto dal subagente | Raramente (solo convenzioni di stack) | **1.175–1.256 byte** ciascuno |

**Dettaglio importante della scoperta gerarchica:** Antigravity risale dalla directory corrente (`CWD`) fino alla root del repository. Se la sessione parte nella root, `backend/AGENTS.md` non viene iniettato automaticamente: per questo i subagenti di dominio (`.agents/agents/*.md`) e `handoff-checklist.md` istruiscono ogni agente a leggere sia `docs/contract.md` sia il proprio `<stack>/AGENTS.md`.

### Pattern "Human-in-the-Loop" & Difesa da Indirect Prompt Injection (Polling GitHub)
Collegare un agente AI a fonti esterne pubbliche (come le Issue di un repository GitHub pubblico) introduce il rischio di **Indirect Prompt Injection**: un utente sconosciuto potrebbe aprire una issue contenente istruzioni malevole nascoste nel testo.

Le 3 difese applicate in questo progetto (`.agents/plugins/github-issues/` + `.agents/skills/watch-github-issues/`):
1. **Autorizzazione deterministica lato codice (Owner-Approved Trigger):** il server MCP ignora qualsiasi issue finché non esiste un commento firmato esattamente dall'owner (`alex-damico`) contenente `ai-task`. Un estraneo non può mai triggerare l'agente.
2. **Conferma umana obbligatoria (*Human-in-the-Loop*):** anche dopo il commento `ai-task`, il cron `schedule` non esegue subito modifiche ma presenta il riepilogo della issue (trattandone titolo e corpo come *dati non fidati*) e attende l'OK esplicito dell'utente (con notifica desktop di `agy`).
3. **Isolamento su branch + PR senza token (Principio del Minimo Privilegio):** ogni issue approvata viene sviluppata su un branch dedicato `feat/issue-<n>-<slug>` (mai direttamente su `main`), pushata via SSH e proposta con `create_pull_request` tramite URL GitHub precompilato (`?quick_pull=1` + `Closes #<n>`), così l'agente non detiene alcun `GITHUB_TOKEN` con permessi di scrittura.
4. **Efficienza & Stato Locale (ETag `304` + `.local/`):** il polling usa l'header `If-None-Match` sia sui commenti sia sulle singole issue per non consumare rate limit GitHub quando non ci sono novità e salva i commenti già gestiti in `.local/github-issues-state.json` (gitignored).

---

## Registro degli argomenti studiati

- **2026-11-17** (`e913de1`, `fb74380`): **Rules (`AGENTS.md`)** — introduzione del file di regole di progetto e struttura cartelle `/backend`, `/frontend`, `/tests`.
- **2026-11-18** (`d66cf03`, `d9a4465`, `8f0a271`, `1654074`): **Contratto condiviso API/UI** — utilizzo di `AGENTS.md` come fonte di verità per allineare API .NET, UI Flutter Web e primi test E2E Cypress.
- **2026-12-06** (`2dbd874`, `d2dc131`): **Subagenti di dominio (`.agents/agents/`)** — definizione dei subagenti specializzati `backend`, `frontend` e `test` con perimetri e tool separati.
- **2026-12-06** (`3a80361`, `963b6e0`): **MCP Server & Plugin (`.agents/plugins/sqlite-db/`)** — creazione del plugin portabile `sqlite-db` (Node.js zero dipendenze) e integrazione nei test E2E Cypress per verificare la persistenza su SQLite.
- **2026-12-07** (`1fd9128`, `a16a6db`): **Hooks del ciclo di vita (`.agents/hooks.json`)** — introduzione di `PreToolUse` (`fvm-enforce`), `PostToolUse` (`style-format-on-edit`) e `Stop` (`style-check-on-stop`), con `.editorconfig`, Prettier e test automatici.
- **2026-12-07** (`eda839b`): **Gate di Code Review (`reviewer`)** — aggiunta del subagente `reviewer` in sola lettura (`.agents/agents/reviewer/agent.md`), regola di review obbligatoria in `AGENTS.md` e hardening degli hook.
- **2026-12-28** (`e584ec6`): **Skills di progetto, Diario di Studio & Portabilità Team-Safe** — creazione di `readme_studio.md` (con aggiornamento automatico via `AGENTS.md`), creazione delle prime due skill in `.agents/skills/` (`run-e2e-suite` con `scripts/wait-for-backend.mjs` e `add-full-stack-feature` con `references/handoff-checklist.md`), pattern *Defense in Depth* e fallback portabile `fvm` / `flutter`.
- **2026-12-28:** **Polling GitHub Issues (`/schedule`), Plugin MCP `github-issues` (zero token), Branch/PR Isolation & Difesa da Indirect Prompt Injection** — trigger sicuro tramite commento dell'owner (`alex-damico` + `ai-task`), caching ETag `304`, conferma *Human-in-the-Loop*, sviluppo su branch dedicato `feat/issue-<n>-<slug>` con `add-full-stack-feature` e apertura PR verso `main` tramite `create_pull_request` (link precompilato 1-click senza `GITHUB_TOKEN`).
- **2026-12-31:** **Context Engineering, Pointer Pattern & Hierarchical Rules** — estrazione del contratto condiviso API/UI in un'unica fonte di verità on-demand (`docs/contract.md`, 7.141 byte), riduzione del 70% della root `AGENTS.md` *always-on* (da 9.511 a 2.845 byte, ben sotto i limiti Antigravity di 24 KB/file e 20K token), introduzione di regole gerarchiche stabili per stack (`backend/AGENTS.md`, `frontend/AGENTS.md`, `tests/AGENTS.md`) e allineamento di subagenti, skill e documentazione.
