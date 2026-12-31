using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Messaging;
using SportReserve.Services.Services;
using SportReserve.Worker.Consumers;
using SportReserve.Worker.Emails;
using SportReserve.Worker.Scheduling;

DotEnvLoader.LoadIfDevelopment();

var builder = Host.CreateApplicationBuilder(args);

builder.Services
    .AddDatabaseOptions()
    .AddRabbitMqOptions()
    .AddSmtpOptions()
    .AddSchedulerOptions()
    .AddReservationOptions();

builder.Services.AddSportReserveDatabase();
builder.Services.AddSingleton<RabbitMqConnection>();
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddSingleton<IEmailSender, SmtpEmailSender>();
builder.Services.AddScoped<EmailContentBuilder>();
builder.Services.AddSingleton<EmailMessageHandler>();
builder.Services.AddHostedService<EmailConsumer>();
builder.Services.AddScoped<ReservationLifecycleService>();
builder.Services.AddHostedService<ReservationLifecycleScheduler>();

using var host = builder.Build();

var logger = host.Services.GetRequiredService<ILogger<Program>>();
var configurationErrors = StartupConfigurationErrors.Validate(host.Services);
if (configurationErrors.Count > 0)
{
    logger.LogCritical("Worker nije pokrenut, konfiguracija nije ispravna:{NewLine}{Errors}",
        Environment.NewLine, string.Join(Environment.NewLine, configurationErrors));
    return 1;
}

if (!await host.Services.GetRequiredService<RabbitMqConnection>().OpenAsync("SportReserve.Worker", CancellationToken.None))
{
    logger.LogCritical("Worker nije pokrenut, RabbitMQ nije dostupan.");
    return 1;
}

await host.RunAsync();
return 0;
