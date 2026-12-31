# Regole Locali Stack: Backend (`/backend`)

Queste convenzioni valgono in aggiunta alla root `AGENTS.md` (si attivano automaticamente se la sessione parte in `/backend`, oppure vengono lette dal subagente `backend`).

## Contratto API & Schema
- Leggi **sempre** `docs/contract.md` prima di progettare o modificare endpoint, payload JSON, limiti di validazione o schema SQLite.

## Convenzioni Tecniche (.NET 11 + SQLite)
- **Persistenza:** usa Entity Framework Core (`Microsoft.EntityFrameworkCore.Sqlite`) sul database locale `backend/data/passwords.db` (auto-creato all'avvio, gitignored).
- **Sicurezza SQL:** usa sempre LINQ/EF Core parametrizzato (o `EF.Functions.Like` con escaping di `%`, `_`, `\`); mai concatenazione di stringhe SQL.
- **CORS:** mantieni abilitato CORS per consentire le richieste dal frontend Flutter Web.
- **Ispezione DB:** il plugin MCP `.agents/plugins/sqlite-db/` espone `sqlite-db` per interrogare `backend/data/passwords.db`.
- **Qualità & Stile:** codice, simboli e commenti rigorosamente in **inglese**; verifica con `dotnet build backend` e `dotnet format whitespace --folder backend --verify-no-changes` (e test backend se presenti).
