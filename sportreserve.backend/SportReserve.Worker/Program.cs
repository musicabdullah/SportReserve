using Microsoft.Extensions.Options;
using SportReserve.Services.Configuration;
using SportReserve.Services.Messaging;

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

var startupLogger = host.Services.GetRequiredService<ILogger<Program>>();
var rabbitMqOptions = host.Services.GetRequiredService<IOptions<RabbitMqOptions>>().Value;

await using (var connection = await RabbitMqConnector.ConnectAsync(rabbitMqOptions, "SportReserve.Worker", startupLogger, CancellationToken.None))
{
    if (connection is null)
    {
        startupLogger.LogCritical("Worker nije pokrenut, RabbitMQ nije dostupan.");
        return 1;
    }

    await using var channel = await connection.CreateChannelAsync();
    await MessagingTopology.DeclareAsync(channel, CancellationToken.None);
    startupLogger.LogInformation("Redovi deklarisani: {Queues}.", string.Join(", ", MessagingTopology.Queues));
}

await host.RunAsync();
return 0;
