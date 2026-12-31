namespace SportReserve.Model.Constants;

public static class PasswordResetRules
{
    public const string CodePattern = "^[0-9]{6}$";
    public const string CodeMessage = "Kod ima tačno 6 cifara.";
    public const int CodeValidMinutes = 15;
    public const int MaxFailedAttempts = 5;
    public const int NewCodeDelaySeconds = 60;
}
