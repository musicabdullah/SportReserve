using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class CorsPolicyOptions
{
    [MinLength(1, ErrorMessage = $"Env varijabla {EnvVars.CorsOrigins} mora sadržavati bar jedan origin (više se odvaja zarezom).")]
    public string[] Origins { get; set; } = [];
}
