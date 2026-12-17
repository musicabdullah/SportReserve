using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class ReservationOptions
{
    [Range(1, 60, ErrorMessage = $"Env varijabla {EnvVars.ReservationHoldMinutes} mora biti broj minuta između 1 i 60.")]
    public int HoldMinutes { get; set; }

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.TimeZone}.")]
    public string TimeZone { get; set; } = string.Empty;
}
