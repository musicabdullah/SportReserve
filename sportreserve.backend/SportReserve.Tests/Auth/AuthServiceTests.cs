using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using SportReserve.API.Security;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Services.Configuration;
using SportReserve.Services.Services;

namespace SportReserve.Tests.Auth;

public class AuthServiceTests
{
    [Fact]
    public async Task Register_UsernameTakenAfterTheCheck_ReturnsFieldError()
    {
        await using var database = await SqliteTestDatabase.CreateAsync();
        await using var context = database.CreateContext(new CompetingRegistrationInterceptor(database));
        var service = new AuthService(
            context,
            new JwtTokenService(Options.Create(new JwtOptions())),
            NullLogger<AuthService>.Instance);

        var exception = await Assert.ThrowsAsync<ValidationException>(() => service.RegisterAsync(
            new RegisterRequest
            {
                FirstName = "Ana",
                LastName = "Anić",
                Username = "ana",
                Email = "druga.ana@example.com",
                Phone = "061 123 456",
                Password = "Lozinka1",
                ConfirmPassword = "Lozinka1",
            },
            CancellationToken.None));

        Assert.Equal(["username"], exception.Errors.Keys);
    }

    // Drugi korisnik se registruje između provjere jedinstvenosti i upisa.
    private sealed class CompetingRegistrationInterceptor(SqliteTestDatabase database) : SaveChangesInterceptor
    {
        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default)
        {
            await using var competing = database.CreateContext();
            var role = await competing.Roles.SingleAsync(entity => entity.Name == AppRoles.User, cancellationToken);
            competing.Users.Add(SqliteTestDatabase.NewUser("ana", role));
            await competing.SaveChangesAsync(cancellationToken);
            return result;
        }
    }
}
