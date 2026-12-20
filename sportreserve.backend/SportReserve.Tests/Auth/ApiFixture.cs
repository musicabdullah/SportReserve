using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using SportReserve.API.Controllers;
using SportReserve.API.Middleware;
using SportReserve.API.Security;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Messaging;
using SportReserve.Services.Services;

namespace SportReserve.Tests.Auth;

// API u memoriji: iste registracije i redoslijed middlewarea kao u Program.cs, samo je baza SQLite, a poruke se pamte umjesto da idu na RabbitMQ.
public sealed class ApiFixture : IAsyncLifetime
{
    public const string JwtKey = "test-key-test-key-test-key-test-key";
    public const string JwtIssuer = "test-issuer";
    public const string JwtAudience = "test-audience";

    private SqliteTestDatabase _database = null!;
    private WebApplication _app = null!;

    public HttpClient Client { get; private set; } = null!;
    public FakeMessagePublisher Publisher { get; } = new();

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();

        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseTestServer();
        builder.Configuration.AddInMemoryCollection(new Dictionary<string, string?>
        {
            [EnvVars.JwtKey] = JwtKey,
            [EnvVars.JwtIssuer] = JwtIssuer,
            [EnvVars.JwtAudience] = JwtAudience,
            [EnvVars.JwtExpiresMinutes] = "120",
        });
        builder.Services.AddJwtOptions();
        builder.Services.AddDbContext<SportReserveDbContext>(_database.Configure);
        builder.Services.AddSportReserveServices();
        builder.Services.AddSingleton<IMessagePublisher>(Publisher);
        builder.Services.AddApiControllers();
        builder.Services.AddJwtAuthentication();
        builder.Services.AddMvcCore().AddApplicationPart(typeof(AuthController).Assembly);

        _app = builder.Build();
        _app.UseMiddleware<ExceptionMiddleware>();
        _app.UseAuthentication();
        _app.UseAuthorization();
        _app.MapControllers();
        await _app.StartAsync();

        Client = _app.GetTestClient();
    }

    public async Task DisposeAsync()
    {
        Client.Dispose();
        await _app.DisposeAsync();
        await _database.DisposeAsync();
    }
}
