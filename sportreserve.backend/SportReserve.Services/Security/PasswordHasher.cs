using System.Security.Cryptography;

namespace SportReserve.Services.Security;

// Isti način hashiranja za lozinke i kodove za reset, u seedu i u radu.
public static class PasswordHasher
{
    // Broj iteracija se ne čuva uz hash, pa bi njegova promjena poništila sve postojeće lozinke.
    private const int Iterations = 600_000;
    private const int SaltSize = 16;
    private const int HashSize = 32;

    public static (string Hash, string Salt) Hash(string value)
    {
        var salt = RandomNumberGenerator.GetBytes(SaltSize);
        return (Convert.ToBase64String(Derive(value, salt)), Convert.ToBase64String(salt));
    }

    // Poređenje traje jednako dugo bez obzira na to gdje se hashevi razlikuju, pa vrijeme odgovora ne otkriva ništa.
    public static bool Verify(string value, string hash, string salt) =>
        CryptographicOperations.FixedTimeEquals(
            Derive(value, Convert.FromBase64String(salt)),
            Convert.FromBase64String(hash));

    private static byte[] Derive(string value, byte[] salt) =>
        Rfc2898DeriveBytes.Pbkdf2(value, salt, Iterations, HashAlgorithmName.SHA256, HashSize);
}
