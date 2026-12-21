/// Pravila reseta lozinke, iste vrijednosti kao backend `PasswordResetRules`.
abstract final class PasswordResetRules {
  static const int codeLength = 6;
  static const int codeValidMinutes = 15;
  static const int newCodeDelaySeconds = 60;
}
