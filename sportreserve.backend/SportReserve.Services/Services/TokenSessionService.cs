using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

// JWT važi do isteka, pa se odjava i deaktivacija računa provjeravaju na svakom zahtjevu.
public class TokenSessionService(
    SportReserveDbContext context,
    IMemoryCache cache,
    ICurrentUserService currentUser,
    ILogger<TokenSessionService> logger) : ITokenSessionService
{
    private static readonly TimeSpan CacheDuration = TimeSpan.FromSeconds(30);

    public async Task<bool> IsValidAsync(Guid tokenId, int userId, CancellationToken cancellationToken)
    {
        var isRevoked = await cache.GetOrCreateAsync(RevokedKey(tokenId), entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = CacheDuration;
            return context.RevokedTokens.AnyAsync(token => token.Jti == tokenId, cancellationToken);
        });
        if (isRevoked)
        {
            return false;
        }

        return await cache.GetOrCreateAsync(ActiveUserKey(userId), entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = CacheDuration;
            return context.Users.AnyAsync(user => user.Id == userId && user.IsActive, cancellationToken);
        });
    }

    // Bez CancellationToken-a: odjava se mora završiti i kad se aplikacija ugasi odmah poslije slanja zahtjeva.
    public async Task RevokeCurrentAsync()
    {
        var tokenId = currentUser.TokenId;
        context.RevokedTokens.Add(new RevokedToken
        {
            Jti = tokenId,
            UserId = currentUser.UserId,
            ExpiresUtc = currentUser.TokenExpiresUtc,
        });
        try
        {
            await context.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            // Dvije istovremene odjave istim tokenom: unique indeks odbije drugu, a token je već opozvan.
            if (!await context.RevokedTokens.AnyAsync(token => token.Jti == tokenId))
            {
                throw;
            }
        }

        cache.Set(RevokedKey(tokenId), true, CacheDuration);
        logger.LogInformation("Odjavljen korisnik {UserId}.", currentUser.UserId);
    }

    // Poslije (de)aktivacije računa: status se pri sljedećem zahtjevu ponovo čita iz baze, pa stari token odmah
    // prestaje da radi, a novi odmah radi.
    public void ForgetUserStatus(int userId) => cache.Remove(ActiveUserKey(userId));

    private static string RevokedKey(Guid tokenId) => $"token-revoked:{tokenId}";

    private static string ActiveUserKey(int userId) => $"user-active:{userId}";
}
