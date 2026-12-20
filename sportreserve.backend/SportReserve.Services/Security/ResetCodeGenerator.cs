using System.Globalization;
using System.Security.Cryptography;

namespace SportReserve.Services.Security;

public static class ResetCodeGenerator
{
    // Šest cifara, i s vodećim nulama (npr. 004217). Isti oblik provjerava PasswordResetRules.CodePattern.
    public static string Create() =>
        RandomNumberGenerator.GetInt32(1_000_000).ToString("D6", CultureInfo.InvariantCulture);
}
