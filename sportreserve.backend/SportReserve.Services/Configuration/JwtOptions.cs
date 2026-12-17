using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class JwtOptions
{
    // HMAC-SHA256 traži ključ od najmanje 256 bita.
    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.JwtKey}.")]
    [MinLength(32, ErrorMessage = $"Env varijabla {EnvVars.JwtKey} mora imati najmanje 32 znaka.")]
    public string Key { get; set; } = string.Empty;

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.JwtIssuer}.")]
    public string Issuer { get; set; } = string.Empty;

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.JwtAudience}.")]
    public string Audience { get; set; } = string.Empty;

    [Range(1, 1440, ErrorMessage = $"Env varijabla {EnvVars.JwtExpiresMinutes} mora biti broj minuta između 1 i 1440.")]
    public int ExpiresMinutes { get; set; }
}
