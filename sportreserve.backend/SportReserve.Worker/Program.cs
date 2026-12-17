using SportReserve.Services.Configuration;

DotEnvLoader.LoadIfDevelopment();

var builder = Host.CreateApplicationBuilder(args);

builder.Services
    .AddDatabaseOptions()
    .AddRabbitMqOptions()
    .AddSmtpOptions()
    .AddSchedulerOptions()
    .AddReservationOptions();

using var host = builder.Build();

var configurationErrors = StartupConfigurationErrors.Validate(host.Services);
if (configurationErrors.Count > 0)
{
    var logger = host.Services.GetRequiredService<ILogger<Program>>();
    logger.LogCritical("Worker nije pokrenut, konfiguracija nije ispravna:{NewLine}{Errors}",
        Environment.NewLine, string.Join(Environment.NewLine, configurationErrors));
    return 1;
}

await host.RunAsync();
return 0;
