using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class SmtpOptions
{
    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.SmtpHost}.")]
    public string Host { get; set; } = string.Empty;

    [Range(1, 65535, ErrorMessage = $"Env varijabla {EnvVars.SmtpPort} mora biti port između 1 i 65535.")]
    public int Port { get; set; }

    // Korisnik i lozinka smiju biti prazni: Mailpit u razvoju ne traži prijavu.
    public string User { get; set; } = string.Empty;

    public string Password { get; set; } = string.Empty;

    public bool UseSsl { get; set; }

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.SmtpFrom}.")]
    [EmailAddress(ErrorMessage = $"Env varijabla {EnvVars.SmtpFrom} mora biti ispravna email adresa.")]
    public string From { get; set; } = string.Empty;
}
