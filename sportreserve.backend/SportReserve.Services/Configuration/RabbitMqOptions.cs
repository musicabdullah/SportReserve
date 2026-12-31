using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class RabbitMqOptions
{
    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.RabbitMqHost}.")]
    public string Host { get; set; } = string.Empty;

    [Range(1, 65535, ErrorMessage = $"Env varijabla {EnvVars.RabbitMqPort} mora biti port između 1 i 65535.")]
    public int Port { get; set; }

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.RabbitMqUser}.")]
    public string User { get; set; } = string.Empty;

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.RabbitMqPassword}.")]
    public string Password { get; set; } = string.Empty;
}
