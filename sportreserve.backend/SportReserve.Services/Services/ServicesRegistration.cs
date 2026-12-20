using Microsoft.Extensions.DependencyInjection;

namespace SportReserve.Services.Services;

public static class ServicesRegistration
{
    public static IServiceCollection AddSportReserveServices(this IServiceCollection services) =>
        services
            .AddMemoryCache()
            .AddScoped<IAuthService, AuthService>()
            .AddScoped<IPasswordResetService, PasswordResetService>()
            .AddScoped<IUserService, UserService>()
            .AddScoped<ITokenSessionService, TokenSessionService>();
}
