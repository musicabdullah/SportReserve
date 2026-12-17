using System.Globalization;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace SportReserve.Services.Configuration;

// Env varijable (JWT_KEY) se ne mapiraju same na sekcije (Jwt:Key), pa se svako polje čita po imenu iz EnvVars.
// Neispravan broj postaje 0 i pada na [Range], čija poruka imenuje varijablu, nikad vrijednost.
public static class OptionsRegistration
{
    public static IServiceCollection AddApiOptions(this IServiceCollection services) =>
        services.AddValidated<ApiOptions>((o, c) =>
        {
            o.Port = ReadInt(c, EnvVars.ApiPort);
        });

    public static IServiceCollection AddDatabaseOptions(this IServiceCollection services) =>
        services.AddValidated<DatabaseOptions>((o, c) =>
        {
            o.Host = ReadString(c, EnvVars.DbHost);
            o.Port = ReadInt(c, EnvVars.DbPort);
            o.Name = ReadString(c, EnvVars.DbName);
            o.User = ReadString(c, EnvVars.DbUser);
            o.Password = ReadString(c, EnvVars.SqlSaPassword);
        });

    public static IServiceCollection AddJwtOptions(this IServiceCollection services) =>
        services.AddValidated<JwtOptions>((o, c) =>
        {
            o.Key = ReadString(c, EnvVars.JwtKey);
            o.Issuer = ReadString(c, EnvVars.JwtIssuer);
            o.Audience = ReadString(c, EnvVars.JwtAudience);
            o.ExpiresMinutes = ReadInt(c, EnvVars.JwtExpiresMinutes);
        });

    public static IServiceCollection AddRabbitMqOptions(this IServiceCollection services) =>
        services.AddValidated<RabbitMqOptions>((o, c) =>
        {
            o.Host = ReadString(c, EnvVars.RabbitMqHost);
            o.Port = ReadInt(c, EnvVars.RabbitMqPort);
            o.User = ReadString(c, EnvVars.RabbitMqUser);
            o.Password = ReadString(c, EnvVars.RabbitMqPassword);
        });

    public static IServiceCollection AddSmtpOptions(this IServiceCollection services)
    {
        services.AddValidated<SmtpOptions>((o, c) =>
        {
            o.Host = ReadString(c, EnvVars.SmtpHost);
            o.Port = ReadInt(c, EnvVars.SmtpPort);
            o.User = ReadString(c, EnvVars.SmtpUser);
            o.Password = ReadString(c, EnvVars.SmtpPassword);
            o.UseSsl = bool.TryParse(c[EnvVars.SmtpUseSsl], out var useSsl) && useSsl;
            o.From = ReadString(c, EnvVars.SmtpFrom);
        });

        // bool nema [Range], pa se neispravna vrijednost (npr. "1", "yes") provjerava nad sirovom varijablom.
        services.AddOptions<SmtpOptions>()
            .Validate<IConfiguration>(
                (options, configuration) => bool.TryParse(configuration[EnvVars.SmtpUseSsl], out _),
                $"Env varijabla {EnvVars.SmtpUseSsl} mora biti true ili false.");

        return services;
    }

    public static IServiceCollection AddCorsPolicyOptions(this IServiceCollection services) =>
        services.AddValidated<CorsPolicyOptions>((o, c) =>
        {
            o.Origins = ReadString(c, EnvVars.CorsOrigins)
                .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        });

    public static IServiceCollection AddReservationOptions(this IServiceCollection services)
    {
        services.AddValidated<ReservationOptions>((o, c) =>
        {
            o.HoldMinutes = ReadInt(c, EnvVars.ReservationHoldMinutes);
            o.TimeZone = ReadString(c, EnvVars.TimeZone);
        });

        services.AddOptions<ReservationOptions>()
            .Validate(
                o => o.TimeZone.Length == 0 || TimeZoneInfo.TryFindSystemTimeZoneById(o.TimeZone, out _),
                $"Env varijabla {EnvVars.TimeZone} nije poznata vremenska zona (npr. Europe/Sarajevo).");

        return services;
    }

    public static IServiceCollection AddSchedulerOptions(this IServiceCollection services) =>
        services.AddValidated<SchedulerOptions>((o, c) =>
        {
            o.HoldExpiryIntervalSeconds = ReadInt(c, EnvVars.HoldExpiryIntervalSeconds);
            o.CompletionIntervalMinutes = ReadInt(c, EnvVars.CompletionIntervalMinutes);
        });

    private static IServiceCollection AddValidated<TOptions>(
        this IServiceCollection services,
        Action<TOptions, IConfiguration> bind)
        where TOptions : class
    {
        services.AddOptions<TOptions>()
            .Configure(bind)
            .ValidateDataAnnotations()
            .ValidateOnStart();

        return services;
    }

    private static string ReadString(IConfiguration configuration, string name) =>
        configuration[name]?.Trim() ?? string.Empty;

    private static int ReadInt(IConfiguration configuration, string name) =>
        int.TryParse(configuration[name], NumberStyles.Integer, CultureInfo.InvariantCulture, out var value) ? value : 0;
}
