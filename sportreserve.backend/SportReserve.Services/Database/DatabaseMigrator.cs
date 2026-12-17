using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace SportReserve.Services.Database;

// Pri startu API-ja SQL Server možda još nije spreman (Docker ga diže paralelno), pa se migracija ponavlja.
// Broj pokušaja i pauza su politika pokretanja, ne vrijednost okruženja, zato nisu u .env.
public static class DatabaseMigrator
{
    private const int MaxAttempts = 10;
    private static readonly TimeSpan DelayBetweenAttempts = TimeSpan.FromSeconds(5);

    public static async Task<bool> MigrateAsync(IServiceProvider services, ILogger logger, CancellationToken cancellationToken)
    {
        for (var attempt = 1; attempt <= MaxAttempts; attempt++)
        {
            try
            {
                await using var scope = services.CreateAsyncScope();
                var context = scope.ServiceProvider.GetRequiredService<SportReserveDbContext>();
                await context.Database.MigrateAsync(cancellationToken);

                logger.LogInformation("Baza {Database} je spremna, migracije primijenjene.", context.Database.GetDbConnection().Database);
                return true;
            }
            catch (Exception exception) when (IsSqlServerUnavailable(exception))
            {
                var sqlError = exception as SqlException ?? (SqlException)exception.InnerException!;
                logger.LogWarning("Baza nije dostupna (pokušaj {Attempt}/{MaxAttempts}): {Error}",
                    attempt, MaxAttempts, sqlError.Message);
            }

            if (attempt < MaxAttempts)
            {
                await Task.Delay(DelayBetweenAttempts, cancellationToken);
            }
        }

        return false;
    }

    // EF strategija izvršavanja umota mrežnu grešku SQL Servera u InvalidOperationException ("transient failure").
    // Sve ostale greške (npr. neispravan model) su greške u kodu i ne ponavljaju se.
    public static bool IsSqlServerUnavailable(Exception exception) =>
        exception is SqlException || exception.InnerException is SqlException;
}
