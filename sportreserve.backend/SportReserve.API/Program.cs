using Microsoft.AspNetCore.Cors.Infrastructure;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.Extensions.Options;
using SportReserve.API.Middleware;
using SportReserve.Model.Responses;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Seed;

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

// Port dolazi iz API_PORT, samo HTTP.
builder.Services.AddOptions<KestrelServerOptions>()
    .Configure<IOptions<ApiOptions>>((kestrel, api) => kestrel.ListenAnyIP(api.Value.Port));

builder.Services.AddControllers()
    .ConfigureApiBehaviorOptions(options =>
    {
        options.InvalidModelStateResponseFactory = context =>
        {
            var errors = context.ModelState
                .Where(entry => entry.Value is { Errors.Count: > 0 })
                .ToDictionary(
                    entry => entry.Key,
                    entry => entry.Value!.Errors.Select(error => error.ErrorMessage).ToArray());

            return new BadRequestObjectResult(new ErrorResponse("Poslani podaci nisu ispravni.", errors));
        };
    });

builder.Services.AddCors();
builder.Services.AddOptions<CorsOptions>()
    .Configure<IOptions<CorsPolicyOptions>>((cors, policy) =>
        cors.AddDefaultPolicy(p => p.WithOrigins(policy.Value.Origins).AllowAnyHeader().AllowAnyMethod()));

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

await using var app = builder.Build();

app.UseMiddleware<ExceptionMiddleware>();

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseCors();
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

await app.RunAsync();
return 0;
