using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.EntityFrameworkCore.Infrastructure;
using SportReserve.Model.Constants;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;

namespace SportReserve.Tests.Auth;

// Baza u memoriji s istim modelom i unique indeksima. Za razliku od SQL Servera razlikuje velika i mala slova.
internal sealed class SqliteTestDatabase : IAsyncDisposable
{
    public const string Password = "test";

    // Hashiranje je namjerno sporo, pa se lozinka hashira jednom za sve testove.
    private static readonly (string Hash, string Salt) HashedPassword = PasswordHasher.Hash(Password);

    private readonly SqliteConnection _connection = new("DataSource=:memory:");

    public static async Task<SqliteTestDatabase> CreateAsync()
    {
        var database = new SqliteTestDatabase();
        await database._connection.OpenAsync();

        await using var context = database.CreateContext();
        await context.Database.EnsureCreatedAsync();
        var admin = new Role { Name = AppRoles.Admin, IsSystem = true };
        var user = new Role { Name = AppRoles.User, IsSystem = true };
        context.AddRange(
            NewUser("desktop", admin),
            NewUser("mobile", user),
            NewUser("neaktivan", user, isActive: false));
        await context.SaveChangesAsync();

        return database;
    }

    public void Configure(DbContextOptionsBuilder options) =>
        options.UseSqlite(_connection)
            .ReplaceService<IModelCustomizer, SqliteModelCustomizer>()
            .AddInterceptors(new AuditInterceptor());

    public SportReserveDbContext CreateContext(params IInterceptor[] interceptors)
    {
        var options = new DbContextOptionsBuilder<SportReserveDbContext>();
        Configure(options);
        options.AddInterceptors(interceptors);
        return new SportReserveDbContext(options.Options);
    }

    public static User NewUser(string username, Role role, bool isActive = true) => new()
    {
        FirstName = "Test",
        LastName = "Korisnik",
        Username = username,
        Email = $"{username}@example.com",
        Phone = "061 000 000",
        PasswordHash = HashedPassword.Hash,
        PasswordSalt = HashedPassword.Salt,
        IsActive = isActive,
        Role = role,
    };

    public ValueTask DisposeAsync() => _connection.DisposeAsync();

    // SQLite ne generiše rowversion, pa kolona dobija zadanu vrijednost i rezervacija se može upisati kroz EF.
    // Vrijednost se ne mijenja pri izmjeni reda, pa SQLite ne otkriva istovremenu izmjenu kao SQL Server.
    private sealed class SqliteModelCustomizer(ModelCustomizerDependencies dependencies) : RelationalModelCustomizer(dependencies)
    {
        public override void Customize(ModelBuilder modelBuilder, DbContext context)
        {
            base.Customize(modelBuilder, context);
            modelBuilder.Entity<Reservation>().Property(reservation => reservation.RowVersion).HasDefaultValueSql("randomblob(8)");
        }
    }
}
