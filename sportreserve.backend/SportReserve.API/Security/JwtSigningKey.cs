using System.Text;
using Microsoft.IdentityModel.Tokens;
using SportReserve.Services.Configuration;

namespace SportReserve.API.Security;

// Isti ključ potpisuje i provjerava token.
internal static class JwtSigningKey
{
    public static SymmetricSecurityKey CreateSigningKey(this JwtOptions options) =>
        new(Encoding.UTF8.GetBytes(options.Key));
}
