# Contratto Condiviso API e UI: Generatore Password

Fonte di verità unica (*Single Source of Truth*) caricata on-demand per allineare `/backend`, `/frontend` e `/tests`.  
Aggiorna **solo questo file** quando aggiungi o modifichi endpoint, schema SQLite, regole di validazione o etichette UI.

## Contratto API (JSON)
- **Endpoint:** `POST http://localhost:5000/genera-password`
- **Modalità Password (default, `mode` omesso o `"password"`):**
  - **Richiesta:** `{"length": 16, "number": true, "symbol": true}` (opzionale `"mode": "password"`, `length` massimo `256`)
  - **Risposta:** `{"password": "..."}`
- **Modalità Passphrase (`"mode": "passphrase"`):**
  - **Richiesta:** `{"mode": "passphrase", "wordCount": 4, "separator": "-", "capitalize": false, "number": false}`
    - `mode`: `"passphrase"` (obbligatorio per attivare la modalità passphrase)
    - `wordCount`: intero opzionale tra `2` e `20` (default `4`), numero di parole italiane generate (ASCII minuscole senza accenti)
    - `separator`: stringa opzionale fino a `3` caratteri (default `"-"`, es. `"-"`, `"_"`, `"."`, `" "`, `""`)
    - `capitalize`: booleano opzionale (default `false`), mette in maiuscolo la prima lettera di ogni parola
    - `number`: booleano opzionale (default `false`), aggiunge un numero casuale (`0`–`99`) in coda a una parola casuale mantenendo invariato il numero di parole separate da `separator`
  - **Risposta:** `{"password": "treno-nuvola-lampada-fiume"}`
  - **Errori di validazione (`400 Bad Request`):** `{"error": "..."}` (es. `mode` non valido, `wordCount` fuori range `2..20`, `separator` oltre `3` caratteri, `length > 256`)
- **Salvataggio Password (SQLite locale):**
  - **Database locale:** file SQLite in `backend/data/passwords.db` (cartella e file creati automaticamente all'avvio del backend; esclusi da Git tramite `.gitignore`).
  - **Schema tabella `saved_passwords`:**
    - `id INTEGER PRIMARY KEY AUTOINCREMENT`
    - `service_name TEXT NOT NULL`
    - `username TEXT NOT NULL`
    - `password TEXT NOT NULL`
    - `notes TEXT NULL` (migrazione automatica idempotente `ALTER TABLE saved_passwords ADD COLUMN notes TEXT NULL` all'avvio su database preesistenti che non contengono ancora la colonna)
    - `created_at TEXT NOT NULL` (ISO 8601 UTC, es. `"2026-12-06T11:00:00Z"`)
  - **`GET http://localhost:5000/saved-passwords` (opzionale `?search=...`):**
    - **Query opzionale `search`:** se omesso o vuoto dopo trim restituisce tutti i servizi; se valorizzato (massimo `100` caratteri dopo trim, altrimenti `400 Bad Request` -> `{"error": "..."}`) filtra in modo case-insensitive per corrispondenza parziale su `service_name`, `username` o `notes` (escaping dei caratteri wildcard `%`, `_`, `\` in SQL `LIKE ... ESCAPE '\'`, query parametrizzata).
    - **Risposta (`200 OK`):** array JSON dei servizi salvati (o filtrati) ordinati dal più recente (`id DESC`):
      `[{"id": 1, "serviceName": "GitHub", "username": "mario.rossi", "password": "...", "notes": "Account lavoro", "createdAt": "2026-12-06T11:00:00Z"}]` (`notes` è `null` se non valorizzato).
  - **`GET http://localhost:5000/saved-passwords/{id}`:**
    - **Risposta (`200 OK`):** dettaglio completo del singolo servizio salvato `{"id": 1, "serviceName": "GitHub", "username": "mario.rossi", "password": "...", "notes": "Account lavoro", "createdAt": "2026-12-06T11:00:00Z"}` (`notes` è `null` se assente), oppure `404 Not Found` (`{"error": "..."}`) se l'`id` non esiste.
  - **`POST http://localhost:5000/saved-passwords`:**
    - **Richiesta:** `{"serviceName": "GitHub", "username": "mario.rossi", "password": "...", "notes": "Account lavoro"}` (`notes` opzionale)
    - **Validazione (`400 Bad Request` -> `{"error": "..."}`):**
      - `serviceName`: obbligatorio (non vuoto dopo trim), massimo `100` caratteri
      - `username`: obbligatorio (non vuoto dopo trim), massimo `150` caratteri
      - `password`: obbligatorio (non vuoto dopo trim), massimo `256` caratteri
      - `notes`: opzionale; se omesso, `null` o solo spazi bianchi dopo trim viene salvato come `null`; se valorizzato (dopo trim), massimo `500` caratteri (`"Notes must not exceed 500 characters."`)
    - **Risposta (`201 Created`):** oggetto salvato `{"id": 1, "serviceName": "...", "username": "...", "password": "...", "notes": null, "createdAt": "..."}`
  - **`PUT http://localhost:5000/saved-passwords/{id}`:**
    - **Richiesta:** `{"serviceName": "GitHub", "username": "mario.rossi", "password": "...", "notes": "Account lavoro"}` (`notes` opzionale)
    - **Validazione (`400 Bad Request` -> `{"error": "..."}`):** stesse regole di `POST /saved-passwords`:
      - `serviceName`: obbligatorio (non vuoto dopo trim), massimo `100` caratteri
      - `username`: obbligatorio (non vuoto dopo trim), massimo `150` caratteri
      - `password`: obbligatorio (non vuoto dopo trim), massimo `256` caratteri
      - `notes`: opzionale; se omesso, `null` o solo spazi bianchi dopo trim viene salvato come `null`; se valorizzato (dopo trim), massimo `500` caratteri (`"Notes must not exceed 500 characters."`)
    - **Risposta:** `200 OK` con l'oggetto aggiornato `{"id": 1, "serviceName": "...", "username": "...", "password": "...", "notes": "...", "createdAt": "..."}` (mantenendo invariati `id` e `createdAt`), oppure `404 Not Found` (`{"error": "..."}`) se l'`id` non esiste.
  - **`DELETE http://localhost:5000/saved-passwords/{id}`:**
    - **Risposta:** `204 No Content` se eliminato, `404 Not Found` (`{"error": "..."}`) se l'`id` non esiste.
- **CORS:** Deve essere abilitato sul backend per accettare richieste dal frontend.

## Etichette UI (per Frontend e Test)
- Navigazione tra schermate:
  - Schermata principale generatore: `"Generatore"`
  - Schermata dedicata ai servizi salvati: `"Servizi Salvati"`
- Schermata `"Generatore"`:
  - Checkbox numeri: `"Includi Numeri"`
  - Checkbox simboli: `"Includi Simboli"`
  - Campo lunghezza: `"Lunghezza"`
  - Pulsante invio: `"Genera Password"`
  - Modalità Passphrase:
    - Selettore modalità: `"Password"` / `"Passphrase"`
    - Campo numero parole: `"Numero di Parole"`
    - Campo/selettore separatore: `"Separatore"`
    - Checkbox maiuscole: `"Iniziali Maiuscole"`
  - Salvataggio della password generata:
    - Campo servizio: `"Nome Servizio"`
    - Campo username: `"Username"`
    - Campo note opzionale: `"Note (opzionale)"` (azzerato dopo il salvataggio andato a buon fine)
    - Pulsante salvataggio: `"Salva Password"`
    - Messaggio conferma salvataggio: `"Password salvata"`
    - Messaggio errore validazione UI: `"Inserisci nome servizio e username"`
- Schermata `"Servizi Salvati"` (elenco, ricerca e dettaglio dei servizi salvati):
  - Titolo schermata: `"Servizi Salvati"`
  - Campo ricerca: `"Cerca servizio"` (filtra tramite `GET /saved-passwords?search=...` su `serviceName`, `username` o `notes`; quando vuoto richiama `GET /saved-passwords`)
  - Azione pulizia ricerca (visibile quando il campo ricerca non è vuoto): `"Pulisci ricerca"`
  - Carica l'elenco tramite `GET /saved-passwords` e mostra ogni servizio salvato; cliccando su un servizio (o aprendone il dettaglio tramite `GET /saved-passwords/{id}`) mostra tutte le informazioni contenute: `"Nome Servizio"`, `"Username"`, `"Password"`, `"Note"` (mostra `"Nessuna nota"` quando `notes` è `null` o vuoto), `"Creata il"`
  - Stato elenco vuoto (senza ricerca attiva): `"Nessun servizio salvato"`
  - Stato elenco vuoto (con ricerca attiva): `"Nessun risultato trovato"`
  - Azioni sul singolo servizio: `"Mostra password"` / `"Nascondi password"` (password mascherata di default), `"Copia"`, `"Modifica"`, `"Elimina"`
  - Modifica di un servizio nel dettaglio (aperta tramite `"Modifica"`):
    - Campi precompilati con i valori correnti del servizio: `"Nome Servizio"`, `"Username"`, `"Password"`, `"Note (opzionale)"` (vuoto se `notes` è `null`; svuotandolo imposta `notes: null`)
    - Pulsante salvataggio modifiche: `"Salva modifiche"` (invia `PUT /saved-passwords/{id}`)
    - Pulsante annullamento modifica: `"Annulla"`
    - Messaggio conferma aggiornamento: `"Servizio aggiornato"`
    - Messaggio errore validazione UI (quando uno o più campi obbligatori sono vuoti): `"Inserisci nome servizio, username e password"`
