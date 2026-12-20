using System.Globalization;
using System.Security.Claims;
using Microsoft.IdentityModel.JsonWebTokens;
using SportReserve.Services.Security;

namespace SportReserve.API.Security;

public class CurrentUserService(IHttpContextAccessor httpContextAccessor) : ICurrentUserService
{
    public int UserId => int.Parse(GetClaim(JwtRegisteredClaimNames.Sub), CultureInfo.InvariantCulture);

    public Guid TokenId => Guid.Parse(GetClaim(JwtRegisteredClaimNames.Jti));

    public DateTime TokenExpiresUtc =>
        DateTimeOffset.FromUnixTimeSeconds(long.Parse(GetClaim(JwtRegisteredClaimNames.Exp), CultureInfo.InvariantCulture)).UtcDateTime;

    private string GetClaim(string type) =>
        httpContextAccessor.HttpContext?.User.FindFirstValue(type)
        ?? throw new InvalidOperationException($"Zahtjev nema prijavljenog korisnika (claim {type}).");
}
