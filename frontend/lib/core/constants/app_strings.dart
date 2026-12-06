/// User-facing Italian UI strings aligned with project specifications.
abstract final class AppStrings {
  static const String appTitle = 'Generatore Password';
  static const String appSubtitle = 'Crea password e passphrase sicure';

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

  static const String networkError =
      'Impossibile contattare il server. Verifica che il backend sia attivo.';
  static const String timeoutError =
      'Richiesta scaduta: il server non risponde.';
  static const String invalidResponseError = 'Risposta non valida dal server.';

  static String serverError(int statusCode) => 'Errore del server: $statusCode';
}
