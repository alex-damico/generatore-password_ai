/// User-facing Italian UI strings aligned with project specifications.
abstract final class AppStrings {
  static const String appTitle = 'Generatore Password';
  static const String appSubtitle = 'Crea password e passphrase sicure';

  static const String navGenerator = 'Generatore';
  static const String navSavedServices = 'Servizi Salvati';
  static const String switchToDarkModeTooltip = 'Passa alla modalità scura';
  static const String switchToLightModeTooltip = 'Passa alla modalità chiara';

  static const String modePassword = 'Password';
  static const String modePassphrase = 'Passphrase';

  static const String lengthLabel = 'Lunghezza';
  static const String lengthHint = 'Es. 16 (max 256)';

  static const String wordCountLabel = 'Numero di Parole';
  static const String wordCountHint = '2 - 20';

  static const String separatorLabel = 'Separatore';
  static const String separatorHint = 'Es. -, _, .';

  static const String includeNumbersLabel = 'Includi Numeri';
  static const String includeSymbolsLabel = 'Includi Simboli';
  static const String capitalizeLabel = 'Iniziali Maiuscole';

  static const String generateButtonLabel = 'Genera Password';
  static const String copyTooltip = 'Copia password';
  static const String copiedSnackbar = 'Password copiata negli appunti!';
  static const String copyFailedSnackbar = 'Impossibile copiare negli appunti.';

  static const String passwordPlaceholder = 'La password apparirà qui';
  static const String passphrasePlaceholder = 'La passphrase apparirà qui';

  static const String saveSectionTitle = 'Salva per un servizio';
  static const String serviceNameLabel = 'Nome Servizio';
  static const String serviceNameHint = 'Es. GitHub';
  static const String usernameLabel = 'Username';
  static const String usernameHint = 'Es. mario.rossi';
  static const String notesOptionalLabel = 'Note (opzionale)';
  static const String notesHint = 'Es. Account lavoro';
  static const String savePasswordButtonLabel = 'Salva Password';
  static const String passwordSavedMessage = 'Password salvata';
  static const String saveValidationError =
      'Inserisci nome servizio e username';
  static const String generateBeforeSaveError =
      'Genera prima una password da salvare.';

  static const String savedServicesTitle = 'Servizi Salvati';
  static const String savedServicesSubtitle =
      'Consulta e gestisci le credenziali salvate';
  static const String searchServicesLabel = 'Cerca servizio';
  static const String clearSearchTooltip = 'Pulisci ricerca';
  static const String noSavedServices = 'Nessun servizio salvato';
  static const String noSearchResults = 'Nessun risultato trovato';
  static const String refreshTooltip = 'Aggiorna elenco';
  static const String retryButtonLabel = 'Riprova';

  static const String passwordFieldLabel = 'Password';
  static const String notesLabel = 'Note';
  static const String noNotesPlaceholder = 'Nessuna nota';
  static const String createdAtLabel = 'Creata il';
  static const String maskedPasswordPlaceholder = '••••••••••••';

  static const String showPasswordAction = 'Mostra password';
  static const String hidePasswordAction = 'Nascondi password';
  static const String copyAction = 'Copia';
  static const String editAction = 'Modifica';
  static const String saveChangesAction = 'Salva modifiche';
  static const String cancelAction = 'Annulla';
  static const String deleteAction = 'Elimina';
  static const String serviceUpdatedSnackbar = 'Servizio aggiornato';
  static const String editValidationError =
      'Inserisci nome servizio, username e password';
  static const String serviceDeletedSnackbar = 'Servizio eliminato.';

  static const String networkError =
      'Impossibile contattare il server. Verifica che il backend sia attivo.';
  static const String timeoutError =
      'Richiesta scaduta: il server non risponde.';
  static const String invalidResponseError = 'Risposta non valida dal server.';

  static String serverError(int statusCode) => 'Errore del server: $statusCode';
}
