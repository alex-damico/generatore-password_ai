# Regole di Progetto: Generatore Password

## Struttura Cartelle
- `/backend`: API REST in .NET 11 (porta `http://localhost:5000`)
- `/frontend`: Interfaccia utente in Flutter Web
- `/tests`: Test End-to-End con Cypress.js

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
- **CORS:** Deve essere abilitato sul backend per accettare richieste dal frontend.

## Etichette UI (per Frontend e Test)
- Checkbox numeri: `"Includi Numeri"`
- Checkbox simboli: `"Includi Simboli"`
- Campo lunghezza: `"Lunghezza"`
- Pulsante invio: `"Genera Password"`
- Modalità Passphrase:
  - Selettore modalità: `"Password"` / `"Passphrase"`
  - Campo numero parole: `"Numero di Parole"`
  - Campo/selettore separatore: `"Separatore"`
  - Checkbox maiuscole: `"Iniziali Maiuscole"`

## Convenzioni di Codice e Lingua
- **Codice in Inglese:** Scrivi tutti i nomi di file, classi, metodi, variabili, proprietà e commenti nel codice rigorosamente in **inglese** (es. `generatePassword`, `includeNumbers`, `length`).
- **Interfaccia Utente in Italiano:** Mantieni in **italiano** esclusivamente le stringhe e le etichette visibili all'utente finale nella UI (come `"Genera Password"`, `"Includi Numeri"`).

## Ambiente e Strumenti
- **Flutter:** Per ogni comando Flutter nell'ambiente va usato il prefisso `fvm` (es. `fvm flutter`, `fvm flutter create`, `fvm flutter run`, `fvm flutter pub get`).


