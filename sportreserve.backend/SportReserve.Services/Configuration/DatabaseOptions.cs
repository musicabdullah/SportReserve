using System.ComponentModel.DataAnnotations;
using Microsoft.Data.SqlClient;

namespace SportReserve.Services.Configuration;

public class DatabaseOptions
{
    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.DbHost}.")]
    public string Host { get; set; } = string.Empty;

    [Range(1, 65535, ErrorMessage = $"Env varijabla {EnvVars.DbPort} mora biti port između 1 i 65535.")]
    public int Port { get; set; }

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.DbName}.")]
    public string Name { get; set; } = string.Empty;

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.DbUser}.")]
    public string User { get; set; } = string.Empty;

    [Required(ErrorMessage = $"Nedostaje env varijabla {EnvVars.SqlSaPassword}.")]
    public string Password { get; set; } = string.Empty;

    // SQL Server u Dockeru ima self-signed certifikat, pa mu se vjeruje bez provjere lanca.
    public string ToConnectionString() =>
        new SqlConnectionStringBuilder
        {
            DataSource = $"{Host},{Port}",
            InitialCatalog = Name,
            UserID = User,
            Password = Password,
            TrustServerCertificate = true,
        }.ConnectionString;
}
