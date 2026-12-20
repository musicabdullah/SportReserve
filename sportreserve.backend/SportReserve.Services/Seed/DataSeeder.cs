using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;

namespace SportReserve.Services.Seed;

// Puni praznu bazu podacima za testiranje. Baza koja već ima korisnike se ne dira.
public static class DataSeeder
{
    public static async Task SeedAsync(IServiceProvider services, ILogger logger, CancellationToken cancellationToken)
    {
        await using var scope = services.CreateAsyncScope();
        var context = scope.ServiceProvider.GetRequiredService<SportReserveDbContext>();
        if (await context.Users.AnyAsync(cancellationToken))
        {
            logger.LogInformation("Baza već ima korisnike, podaci za testiranje se ne upisuju.");
            return;
        }

        var options = scope.ServiceProvider.GetRequiredService<IOptions<ReservationOptions>>().Value;
        var data = SeedData.Create(
            DateTime.UtcNow, TimeZoneInfo.FindSystemTimeZoneById(options.TimeZone), options.HoldMinutes);

        // Jedan SaveChanges je jedna transakcija: upiše se sve ili ništa.
        context.AddRange(data.Entities);
        await context.SaveChangesAsync(cancellationToken);

        logger.LogInformation("Podaci za testiranje su upisani, ukupno zapisa: {Count}.", data.Entities.Count);
    }
}
