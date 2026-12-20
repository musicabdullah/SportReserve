using System.Globalization;
using System.Security.Cryptography;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;

namespace SportReserve.Services.Seed;

internal sealed class UserSeed
{
    private const int DeactivatedDaysAgo = 6;
    private const string Password = "test";
    private const string ImageContentType = "image/png";
    private static readonly TimeSpan ResetCodeLifetime = TimeSpan.FromMinutes(15);
    private static readonly TimeSpan TokenLifetime = TimeSpan.FromHours(1);

    private readonly DateTime _nowUtc;
    private readonly ReferenceSeed _reference;

    // Svi korisnici iz seeda imaju istu, javno objavljenu lozinku, pa se hashira jednom da prvi start ne traje dugo.
    // Pri registraciji svaki korisnik dobija svoj salt.
    private readonly (string Hash, string Salt) _password = PasswordHasher.Hash(Password);

    public UserSeed(DateTime nowUtc, ReferenceSeed reference)
    {
        _nowUtc = nowUtc;
        _reference = reference;

        Admin = CreateUser("Damir", "Hasić", "desktop", "Sarajevo", registeredDaysAgo: 210);
        Admin.Role = reference.AdminRole;

        Mobile = CreateUser("Amra", "Hodžić", "mobile", "Mostar", registeredDaysAgo: 209, image: "avatar-1.png");

        Others =
        [
            CreateUser("Haris", "Begić", "haris.begic", "Mostar", registeredDaysAgo: 208, image: "avatar-2.png"),
            CreateUser("Lejla", "Mehić", "lejla.mehic", "Sarajevo", registeredDaysAgo: 207, image: "avatar-3.png"),
            CreateUser("Emir", "Kovač", "emir.kovac", "Sarajevo", registeredDaysAgo: 206, image: "avatar-4.png"),
            CreateUser("Sara", "Jukić", "sara.jukic", "Banja Luka", registeredDaysAgo: 205, image: "avatar-5.png"),
            CreateUser("Tarik", "Alić", "tarik.alic", "Tuzla", registeredDaysAgo: 204, image: "avatar-6.png"),
            CreateUser("Nedim", "Šabić", "nedim.sabic", "Zenica", registeredDaysAgo: 203),
            CreateUser("Ajla", "Delić", "ajla.delic", "Bihać", registeredDaysAgo: 202),
            CreateUser("Dino", "Karić", "dino.karic", "Tuzla", registeredDaysAgo: 180, isActive: false),
            CreateUser("Jelena", "Savić", "jelena.savic", "Banja Luka", registeredDaysAgo: 150, isActive: false),
            CreateUser("Marko", "Perić", "marko.peric", "Mostar", registeredDaysAgo: 120),
            CreateUser("Adnan", "Softić", "adnan.softic", "Konjic", registeredDaysAgo: 80),
            CreateUser("Ivana", "Marić", "ivana.maric", "Mostar", registeredDaysAgo: 45),
            CreateUser("Selma", "Hadžić", "selma.hadzic", "Sarajevo", registeredDaysAgo: 12),
            CreateUser("Kenan", "Bašić", "kenan.basic", city: null, registeredDaysAgo: 2),
        ];

        PasswordResetCodes =
        [
            CreateResetCode(Others[0], daysAgo: 40, failedAttempts: 1, isUsed: true),
            CreateResetCode(Others[3], daysAgo: 20, failedAttempts: 5, isUsed: false),
            CreateResetCode(Mobile, daysAgo: 9, failedAttempts: 0, isUsed: true),
        ];

        RevokedTokens =
        [
            CreateRevokedToken(Admin, daysAgo: 8),
            CreateRevokedToken(Mobile, daysAgo: 5),
            CreateRevokedToken(Others[1], daysAgo: 2),
        ];
    }

    public User Admin { get; }

    // Korisnik za pregled mobilne aplikacije (mobile/test), s bogatijom historijom od ostalih.
    public User Mobile { get; }

    // Neaktivnim korisnicima je ModifiedAt vrijeme deaktivacije.
    public IReadOnlyList<User> Others { get; }
    public IReadOnlyList<PasswordResetCode> PasswordResetCodes { get; }
    public IReadOnlyList<RevokedToken> RevokedTokens { get; }

    public IEnumerable<BaseEntity> All => [Admin, Mobile, .. Others, .. PasswordResetCodes, .. RevokedTokens];

    private User CreateUser(
        string firstName, string lastName, string username, string? city, int registeredDaysAgo,
        string? image = null, bool isActive = true) =>
        new()
        {
            FirstName = firstName,
            LastName = lastName,
            Username = username,
            Email = $"{username}@example.com",
            Phone = $"061 000 {registeredDaysAgo:000}",
            PasswordHash = _password.Hash,
            PasswordSalt = _password.Salt,
            IsActive = isActive,
            Role = _reference.UserRole,
            City = city is null ? null : _reference.Cities.Single(entity => entity.Name == city),
            ProfileImage = image is null ? null : ReadImage(image),
            ProfileImageContentType = image is null ? null : ImageContentType,
            CreatedAt = _nowUtc.AddDays(-registeredDaysAgo),
            ModifiedAt = isActive ? null : _nowUtc.AddDays(-DeactivatedDaysAgo),
        };

    private static byte[] ReadImage(string fileName)
    {
        var resourceName = $"{typeof(UserSeed).Namespace}.Images.{fileName}";
        using var stream = typeof(UserSeed).Assembly.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException($"Slika {resourceName} nije ugrađena u projekat.");

        using var image = new MemoryStream();
        stream.CopyTo(image);
        return image.ToArray();
    }

    private PasswordResetCode CreateResetCode(User user, int daysAgo, int failedAttempts, bool isUsed)
    {
        var createdAt = _nowUtc.AddDays(-daysAgo);
        var code = RandomNumberGenerator.GetInt32(1_000_000).ToString("D6", CultureInfo.InvariantCulture);
        var (hash, salt) = PasswordHasher.Hash(code);
        return new PasswordResetCode
        {
            User = user,
            CodeHash = hash,
            CodeSalt = salt,
            FailedAttempts = failedAttempts,
            CreatedAt = createdAt,
            ExpiresUtc = createdAt + ResetCodeLifetime,
            InvalidatedAt = isUsed ? createdAt.AddMinutes(4) : null,
        };
    }

    private RevokedToken CreateRevokedToken(User user, int daysAgo)
    {
        var createdAt = _nowUtc.AddDays(-daysAgo);
        return new RevokedToken { User = user, Jti = Guid.NewGuid(), CreatedAt = createdAt, ExpiresUtc = createdAt + TokenLifetime };
    }
}
