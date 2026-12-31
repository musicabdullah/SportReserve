using Microsoft.AspNetCore.Cors.Infrastructure;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.Extensions.Options;
using Microsoft.OpenApi;
using SportReserve.API.Controllers;
using SportReserve.API.Messaging;
using SportReserve.API.Middleware;
using SportReserve.API.Security;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Messaging;
using SportReserve.Services.Seed;
using SportReserve.Services.Services;

DotEnvLoader.LoadIfDevelopment();

var builder = WebApplication.CreateBuilder(args);

builder.Services
    .AddApiOptions()
    .AddDatabaseOptions()
    .AddJwtOptions()
    .AddRabbitMqOptions()
    .AddCorsPolicyOptions()
    .AddReservationOptions();

builder.Services.AddSportReserveDatabase();
builder.Services.AddSportReserveServices();
builder.Services.AddSingleton<RabbitMqConnection>();
builder.Services.AddSingleton<IMessagePublisher, RabbitMqMessagePublisher>();

// Port dolazi iz API_PORT, samo HTTP.
builder.Services.AddOptions<KestrelServerOptions>()
    .Configure<IOptions<ApiOptions>>((kestrel, api) => kestrel.ListenAnyIP(api.Value.Port));

builder.Services.AddApiControllers();
builder.Services.AddJwtAuthentication();

builder.Services.AddCors();
builder.Services.AddOptions<CorsOptions>()
    .Configure<IOptions<CorsPolicyOptions>>((cors, policy) =>
        cors.AddDefaultPolicy(p => p.WithOrigins(policy.Value.Origins).AllowAnyHeader().AllowAnyMethod()));

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(options =>
{
    options.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "JWT",
    });
    options.AddSecurityRequirement(document => new OpenApiSecurityRequirement
    {
        [new OpenApiSecuritySchemeReference("Bearer", document)] = [],
    });
});

await using var app = builder.Build();

app.UseMiddleware<ExceptionMiddleware>();

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseCors();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();

var configurationErrors = StartupConfigurationErrors.Validate(app.Services);
if (configurationErrors.Count > 0)
{
    app.Logger.LogCritical("API nije pokrenut, konfiguracija nije ispravna:{NewLine}{Errors}",
        Environment.NewLine, string.Join(Environment.NewLine, configurationErrors));
    return 1;
}

// Kestrel počne slušati tek poslije migracije, pa Docker healthcheck (TCP na port) znači i "baza spremna".
if (!await DatabaseMigrator.MigrateAsync(app.Services, app.Logger, app.Lifetime.ApplicationStopping))
{
    app.Logger.LogCritical("API nije pokrenut, baza nije dostupna.");
    return 1;
}

await DataSeeder.SeedAsync(app.Services, app.Logger, app.Lifetime.ApplicationStopping);

if (!await app.Services.GetRequiredService<RabbitMqConnection>().OpenAsync("SportReserve.API", app.Lifetime.ApplicationStopping))
{
    app.Logger.LogCritical("API nije pokrenut, RabbitMQ nije dostupan.");
    return 1;
}

await app.RunAsync();
return 0;
