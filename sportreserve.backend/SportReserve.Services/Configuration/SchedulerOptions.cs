using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class SchedulerOptions
{
    [Range(1, 3600, ErrorMessage = $"Env varijabla {EnvVars.HoldExpiryIntervalSeconds} mora biti broj sekundi između 1 i 3600.")]
    public int HoldExpiryIntervalSeconds { get; set; }

    [Range(1, 1440, ErrorMessage = $"Env varijabla {EnvVars.CompletionIntervalMinutes} mora biti broj minuta između 1 i 1440.")]
    public int CompletionIntervalMinutes { get; set; }
}
