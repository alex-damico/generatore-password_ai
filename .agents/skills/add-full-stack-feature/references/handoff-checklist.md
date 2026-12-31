# Handoff Checklist per `add-full-stack-feature`

Riferimento operativo letto on-demand dal coordinatore quando delega i lavori ai subagenti di dominio durante l'implementazione di una feature full-stack.

## Prompt di delega -> `backend`

Includi sempre nel prompt:
- Riepilogo del requisito e riferimento esatto alle sezioni aggiornate di `docs/contract.md` (più le convenzioni locali in `backend/AGENTS.md`).
- Vincolo di perimetro: modificare solo `/backend`.
- Richiesta esplicita di:
  - persistenza tramite Entity Framework Core (`PasswordsDbContext` / LINQ parametrizzato o `EF.Functions.Like` con escaping wildcard, evitando SQL raw non parametrizzato);
  - validazione input (`400 Bad Request` -> `{"error": "..."}`) e gestione `404 Not Found`;
  - codice, simboli e commenti rigorosamente in inglese;
  - verifica con `dotnet build backend` (e test backend se presenti).

## Prompt di delega -> `frontend`

Includi sempre nel prompt:
- Riepilogo del requisito, payload API e **tutte le stringhe UI italiane esatte** da `docs/contract.md` (più le convenzioni locali in `frontend/AGENTS.md`).
- Vincolo di perimetro: modificare solo `/frontend`.
- Richiesta esplicita di:
  - usare `fvm` per i comandi Flutter/Dart se installato nel `PATH`, altrimenti `flutter`/`dart` direttamente;
  - esporre correttamente la semantica accessibilità per Flutter Web (label/tooltip chiari per Cypress);
  - codice, classi, metodi e commenti rigorosamente in inglese;
  - eseguire `fvm flutter test` e `fvm dart analyze --fatal-infos` (oppure `flutter test` e `dart analyze --fatal-infos` se `fvm` non è installato).

## Prompt di delega -> `test`

Includi sempre nel prompt:
- Riepilogo dei nuovi flussi UI e delle etichette italiane esatte da `docs/contract.md` (più le convenzioni locali in `tests/AGENTS.md`).
- Vincolo di perimetro: modificare solo `/tests`.
- Richiesta esplicita di:
  - testare tramite interazione reale nel browser (non suite di soli test API diretti);
  - coprire happy path, edge case di validazione in UI e aggiornamento a schermo;
  - verificare persistenza/eliminazione su `backend/data/passwords.db` tramite i comandi Cypress MCP (`cy.mcpReadQuery`, ecc.) preservando eventuali record preesistenti se la feature tocca SQLite;
  - aggiornare `tests/README.md` se vengono aggiunti nuovi scenari.

## Prompt di delega -> `reviewer`

Includi sempre nel prompt:
- Elenco dei file/aree modificati e dei risultati dei test già eseguiti.
- Richiesta di verifica completa rispetto alla checklist di `.agents/agents/reviewer/agent.md` e verdetto finale `APPROVE` / `REQUEST_CHANGES`.
