using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using SportReserve.Services.Configuration;

namespace SportReserve.Tests.Configuration;

public class OptionsValidationTests
{
    private static readonly Dictionary<string, string?> ValidApiConfiguration = new()
    {
        [EnvVars.ApiPort] = "5080",
        [EnvVars.DbHost] = "localhost",
        [EnvVars.DbPort] = "1433",
        [EnvVars.DbName] = "230183",
        [EnvVars.DbUser] = "sa",
        [EnvVars.SqlSaPassword] = "Lozinka!123",
        [EnvVars.JwtKey] = "test-key-test-key-test-key-test-key",
        [EnvVars.JwtIssuer] = "SportReserve.API",
        [EnvVars.JwtAudience] = "SportReserve.Clients",
        [EnvVars.JwtExpiresMinutes] = "120",
        [EnvVars.RabbitMqHost] = "localhost",
        [EnvVars.RabbitMqPort] = "5672",
        [EnvVars.RabbitMqUser] = "guest",
        [EnvVars.RabbitMqPassword] = "guest",
        [EnvVars.CorsOrigins] = "http://localhost:5080",
        [EnvVars.ReservationHoldMinutes] = "10",
        [EnvVars.TimeZone] = "Europe/Sarajevo",
    };

    [Fact]
    public void EmptyConfiguration_ReportsEveryRequiredApiVariableByName()
    {
        var errors = ValidateApi(new Dictionary<string, string?>());

        foreach (var name in ValidApiConfiguration.Keys)
        {
            Assert.Contains(errors, error => error.Contains(name));
        }
    }

    [Fact]
    public void CompleteConfiguration_PassesValidation()
    {
        Assert.Empty(ValidateApi(ValidApiConfiguration));
    }

    [Fact]
    public void InvalidValue_IsReportedByNameWithoutRevealingValue()
    {
        var configuration = new Dictionary<string, string?>(ValidApiConfiguration)
        {
            [EnvVars.JwtKey] = "kratkiTajniKljuc",
            [EnvVars.DbPort] = "nije-broj",
            [EnvVars.TimeZone] = "Mars/Olympus",
        };

        var errors = ValidateApi(configuration);

        Assert.Contains(errors, error => error.Contains(EnvVars.JwtKey));
        Assert.Contains(errors, error => error.Contains(EnvVars.DbPort));
        Assert.Contains(errors, error => error.Contains(EnvVars.TimeZone));
        Assert.DoesNotContain(errors, error => error.Contains("kratkiTajniKljuc") || error.Contains("nije-broj"));
    }

    [Fact]
    public void ApiRegistration_DoesNotRequireSmtp()
    {
        var errors = ValidateApi(ValidApiConfiguration);

        Assert.DoesNotContain(errors, error => error.Contains(EnvVars.SmtpHost));
    }

    [Theory]
    [InlineData("1")]
    [InlineData("yes")]
    [InlineData(null)]
    public void SmtpUseSsl_MustBeTrueOrFalse(string? value)
    {
        var errors = ValidateSmtp(value);

        Assert.Contains(errors, error => error.Contains(EnvVars.SmtpUseSsl));
    }

    [Theory]
    [InlineData("true")]
    [InlineData("false")]
    public void SmtpUseSsl_AcceptsBoolean(string value)
    {
        Assert.Empty(ValidateSmtp(value));
    }

    private static IReadOnlyList<string> ValidateApi(Dictionary<string, string?> values) =>
        Validate(values, services => services
            .AddApiOptions()
            .AddDatabaseOptions()
            .AddJwtOptions()
            .AddRabbitMqOptions()
            .AddCorsPolicyOptions()
            .AddReservationOptions());

    private static IReadOnlyList<string> ValidateSmtp(string? useSsl) =>
        Validate(
            new Dictionary<string, string?>
            {
                [EnvVars.SmtpHost] = "localhost",
                [EnvVars.SmtpPort] = "1025",
                [EnvVars.SmtpUseSsl] = useSsl,
                [EnvVars.SmtpFrom] = "no-reply@sportreserve.local",
            },
            services => services.AddSmtpOptions());

    private static IReadOnlyList<string> Validate(Dictionary<string, string?> values, Action<IServiceCollection> register)
    {
        var services = new ServiceCollection();
        services.AddSingleton<IConfiguration>(new ConfigurationBuilder().AddInMemoryCollection(values).Build());
        register(services);

        using var provider = services.BuildServiceProvider();
        return StartupConfigurationErrors.Validate(provider);
    }
}
