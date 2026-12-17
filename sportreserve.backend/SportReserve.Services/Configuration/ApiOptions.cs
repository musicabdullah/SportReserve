using System.ComponentModel.DataAnnotations;

namespace SportReserve.Services.Configuration;

public class ApiOptions
{
    [Range(1, 65535, ErrorMessage = $"Env varijabla {EnvVars.ApiPort} mora biti port između 1 i 65535.")]
    public int Port { get; set; }
}
