using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using SportReserve.Services.Configuration;

namespace SportReserve.Services.Database;

public static class DatabaseRegistration
{
    public static IServiceCollection AddSportReserveDatabase(this IServiceCollection services) =>
        services.AddDbContext<SportReserveDbContext>((provider, options) => options
            .UseSqlServer(provider.GetRequiredService<IOptions<DatabaseOptions>>().Value.ToConnectionString())
            .AddInterceptors(new AuditInterceptor()));
}
