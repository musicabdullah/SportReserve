using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

public class AuthService(
    SportReserveDbContext context,
    ITokenService tokenService,
    ILogger<AuthService> logger) : IAuthService
{
    public const string AccountDeactivatedMessage = "Vaš račun je deaktiviran. Obratite se administratoru.";

    // Za nepostojeći račun se provjerava ova lozinka, da vrijeme odgovora ne otkriva da račun ne postoji.
    private static readonly (string Hash, string Salt) UnknownAccountPassword = PasswordHasher.Hash(Guid.NewGuid().ToString());

    public async Task<AuthResponse> RegisterAsync(RegisterRequest request, CancellationToken cancellationToken)
    {
        await ThrowIfTakenAsync(request, cancellationToken);

        var (hash, salt) = PasswordHasher.Hash(request.Password);
        var user = new User
        {
            FirstName = request.FirstName.Trim(),
            LastName = request.LastName.Trim(),
            Username = request.Username,
            Email = request.Email,
            Phone = request.Phone,
            PasswordHash = hash,
            PasswordSalt = salt,
            Role = await context.Roles.SingleAsync(role => role.Name == AppRoles.User, cancellationToken),
        };

        context.Users.Add(user);
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            // Drugi zahtjev je u međuvremenu zauzeo isti email ili korisničko ime, pa ga je odbio unique indeks.
            await ThrowIfTakenAsync(request, cancellationToken);
            throw;
        }

        logger.LogInformation("Registrovan korisnik {UserId}.", user.Id);
        return await CreateResponseAsync(user.Id, AppRoles.User, cancellationToken);
    }

    public async Task<AuthResponse> LoginAsync(LoginRequest request, CancellationToken cancellationToken)
    {
        var login = request.UsernameOrEmail.Trim();
        var user = await context.Users
            .Where(entity => entity.Username == login || entity.Email == login)
            .Select(entity => new { entity.Id, entity.PasswordHash, entity.PasswordSalt, entity.IsActive, Role = entity.Role.Name })
            .FirstOrDefaultAsync(cancellationToken);

        var (hash, salt) = user is null ? UnknownAccountPassword : (user.PasswordHash, user.PasswordSalt);
        var isPasswordCorrect = PasswordHasher.Verify(request.Password, hash, salt);
        if (user is null || !isPasswordCorrect)
        {
            throw new BusinessException("Pogrešno korisničko ime, email ili lozinka.");
        }

        if (!user.IsActive)
        {
            throw new ForbiddenException(AccountDeactivatedMessage);
        }

        ThrowIfWrongApp(request.ClientApp, user.Role);

        logger.LogInformation("Prijavljen korisnik {UserId}, aplikacija {ClientApp}.", user.Id, request.ClientApp);
        return await CreateResponseAsync(user.Id, user.Role, cancellationToken);
    }

    private async Task ThrowIfTakenAsync(RegisterRequest request, CancellationToken cancellationToken)
    {
        var errors = new Dictionary<string, string[]>();
        if (await context.Users.AnyAsync(user => user.Email == request.Email, cancellationToken))
        {
            errors["email"] = ["Email je već registrovan."];
        }

        if (await context.Users.AnyAsync(user => user.Username == request.Username, cancellationToken))
        {
            errors["username"] = ["Korisničko ime je zauzeto."];
        }

        if (errors.Count > 0)
        {
            throw new ValidationException(ValidationException.DefaultMessage, errors);
        }
    }

    private static void ThrowIfWrongApp(ClientApp? clientApp, string role)
    {
        if (clientApp == ClientApp.Desktop && role != AppRoles.Admin)
        {
            throw new ForbiddenException("Desktop aplikaciju mogu koristiti samo administratori.");
        }

        if (clientApp == ClientApp.Mobile && role != AppRoles.User)
        {
            throw new ForbiddenException(
                "Mobilna aplikacija je namijenjena korisnicima. Administratori koriste desktop aplikaciju.");
        }
    }

    private async Task<AuthResponse> CreateResponseAsync(int userId, string role, CancellationToken cancellationToken)
    {
        var token = tokenService.Create(userId, role);
        var profile = await context.Users.Where(user => user.Id == userId).SelectProfile(context).SingleAsync(cancellationToken);
        return new AuthResponse(token.Value, token.ExpiresUtc, profile);
    }
}
