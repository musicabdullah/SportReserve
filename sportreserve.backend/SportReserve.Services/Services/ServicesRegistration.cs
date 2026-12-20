using Microsoft.Extensions.DependencyInjection;

namespace SportReserve.Services.Services;

public static class ServicesRegistration
{
    public static IServiceCollection AddSportReserveServices(this IServiceCollection services) =>
        services
            .AddMemoryCache()
            .AddScoped<IAuthService, AuthService>()
            .AddScoped<IUserService, UserService>()
            .AddScoped<ITokenSessionService, TokenSessionService>();
}
