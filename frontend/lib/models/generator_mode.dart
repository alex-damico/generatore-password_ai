/// Supported generation modes matching the backend API contract.
enum GeneratorMode {
  password('password'),
  passphrase('passphrase');

  const GeneratorMode(this.apiValue);

  final String apiValue;
}
