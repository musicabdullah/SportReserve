using System.Net;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;
using SportReserve.API.Controllers;
using SportReserve.API.Middleware;
using SportReserve.API.Security;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;

namespace SportReserve.Tests.Auth;

public class AuthEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private readonly HttpClient _client = fixture.Client;

    [Fact]
    public async Task Register_ReturnsWorkingTokenForUserRole()
    {
        var (status, body) = await PostAsync("/auth/register", ValidRegistration("nova.osoba"));

        Assert.Equal(HttpStatusCode.Created, status);
        var (profileStatus, profile) = await GetMeAsync(Token(body));
        Assert.Equal(HttpStatusCode.OK, profileStatus);
        Assert.Equal("nova.osoba", profile.GetProperty("username").GetString());
        Assert.Equal(AppRoles.User, profile.GetProperty("role").GetString());
    }

    [Fact]
    public async Task Register_IgnoresRoleSentByClient()
    {
        var request = ValidRegistration("napadac");
        request["role"] = AppRoles.Admin;
        request["roleId"] = 1;
        request["isAdmin"] = true;

        var (status, body) = await PostAsync("/auth/register", request);

        Assert.Equal(HttpStatusCode.Created, status);
        Assert.Equal(AppRoles.User, body.GetProperty("user").GetProperty("role").GetString());
        Assert.Equal(HttpStatusCode.Forbidden, (await LoginAsync("napadac", "Lozinka1", "Desktop")).Status);
    }

    [Theory]
    [InlineData("firstName", " ", "Ime je obavezno.")]
    [InlineData("lastName", "", "Prezime je obavezno.")]
    [InlineData("username", "ab", "Korisničko ime mora imati")]
    [InlineData("username", "ana@x.ba", "Korisničko ime mora imati")]
    [InlineData("email", "nije-email", "Email mora biti u formatu")]
    [InlineData("email", "ana@domena", "Email mora biti u formatu")]
    [InlineData("email", "ana@domena..ba", "Email mora biti u formatu")]
    [InlineData("phone", "061-abc", "Telefon mora imati")]
    [InlineData("phone", "0611234", "Telefon mora imati")]
    [InlineData("password", "Kratka1", "Lozinka mora imati")]
    [InlineData("password", "samoslova", "Lozinka mora imati")]
    [InlineData("password", "1234567890", "Lozinka mora imati")]
    [InlineData("confirmPassword", "Drugacija1", "Lozinke se ne podudaraju.")]
    public async Task Register_InvalidField_ReturnsMessageForThatField(string field, string value, string message)
    {
        var request = ValidRegistration("validacija");
        request[field] = value;

        var (status, body) = await PostAsync("/auth/register", request);

        Assert.Equal(HttpStatusCode.BadRequest, status);
        Assert.StartsWith(message, FieldError(body, field));
    }

    [Fact]
    public async Task Register_TakenEmailAndUsername_ReportsBoth()
    {
        var (status, body) = await PostAsync("/auth/register", ValidRegistration("mobile"));

        Assert.Equal(HttpStatusCode.BadRequest, status);
        Assert.Equal("Email je već registrovan.", FieldError(body, "email"));
        Assert.Equal("Korisničko ime je zauzeto.", FieldError(body, "username"));
    }

    [Theory]
    [InlineData("desktop", "Desktop", HttpStatusCode.OK)]
    [InlineData("desktop@example.com", "Desktop", HttpStatusCode.OK)]
    [InlineData("desktop", "Mobile", HttpStatusCode.Forbidden)]
    [InlineData("mobile", "Mobile", HttpStatusCode.OK)]
    [InlineData("mobile@example.com", "Mobile", HttpStatusCode.OK)]
    [InlineData("mobile", "Desktop", HttpStatusCode.Forbidden)]
    public async Task Login_AllowsOnlyTheAppForTheRole(string login, string clientApp, HttpStatusCode expected)
    {
        var (status, body) = await LoginAsync(login, SqliteTestDatabase.Password, clientApp);

        Assert.Equal(expected, status);
        Assert.Equal(expected == HttpStatusCode.OK, body.TryGetProperty("token", out _));
    }

    [Fact]
    public async Task Login_UnknownAccountAndWrongPassword_AreIndistinguishable()
    {
        var unknown = await LoginAsync("ne.postoji", SqliteTestDatabase.Password, "Mobile");
        var wrongPassword = await LoginAsync("mobile", "pogresna", "Mobile");

        Assert.Equal(HttpStatusCode.BadRequest, unknown.Status);
        Assert.Equal(HttpStatusCode.BadRequest, wrongPassword.Status);
        Assert.Equal(unknown.Body.GetRawText(), wrongPassword.Body.GetRawText());
    }

    [Fact]
    public async Task Login_InactiveAccount_IsRevealedOnlyWithCorrectPassword()
    {
        Assert.Equal(HttpStatusCode.Forbidden, (await LoginAsync("neaktivan", SqliteTestDatabase.Password, "Mobile")).Status);
        Assert.Equal(HttpStatusCode.BadRequest, (await LoginAsync("neaktivan", "pogresna", "Mobile")).Status);
    }

    [Fact]
    public async Task Login_WithoutClientApp_ReportsField()
    {
        var (status, body) = await PostAsync("/auth/login", new { usernameOrEmail = "mobile", password = "test" });

        Assert.Equal(HttpStatusCode.BadRequest, status);
        Assert.Equal("Aplikacija je obavezna.", FieldError(body, "clientApp"));
    }

    [Theory]
    [InlineData("{\"usernameOrEmail\":\"mobile\",\"password\":\"test\",\"clientApp\":\"Web\"}", true)]
    [InlineData("{\"usernameOrEmail\":\"mobile\",\"password\":\"test\",\"clientApp\":1}", true)]
    [InlineData("{\"usernameOrEmail\":\"mobile\",\"password\":\"test\",\"clientApp\":\"Mobile, Desktop\"}", true)]
    [InlineData("{pokvaren", false)]
    [InlineData("", false)]
    public async Task UnreadableBody_DoesNotLeakParserDetails(string json, bool isFieldKnown)
    {
        using var content = new StringContent(json, Encoding.UTF8, "application/json");
        using var response = await _client.PostAsync("/auth/login", content);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(ValidationException.DefaultMessage, body.GetProperty("message").GetString());
        Assert.Equal(isFieldKnown, body.TryGetProperty("errors", out var errors));
        if (isFieldKnown)
        {
            var error = Assert.Single(errors.EnumerateObject());
            Assert.Equal("clientApp", error.Name);
            Assert.Equal(ControllersRegistration.InvalidValueMessage, error.Value[0].GetString());
        }
    }

    [Fact]
    public async Task Logout_RevokesOnlyThatToken()
    {
        var first = Token((await LoginAsync("mobile", SqliteTestDatabase.Password, "Mobile")).Body);
        var second = Token((await LoginAsync("mobile", SqliteTestDatabase.Password, "Mobile")).Body);
        // Prvi zahtjev kešira da je token važeći; odjava to mora odmah poništiti.
        Assert.Equal(HttpStatusCode.OK, (await GetMeAsync(first)).Status);

        using (var logout = await SendAsync(HttpMethod.Post, "/auth/logout", first))
        {
            Assert.Equal(HttpStatusCode.NoContent, logout.StatusCode);
        }

        Assert.Equal(HttpStatusCode.Unauthorized, (await GetMeAsync(first)).Status);
        Assert.Equal(HttpStatusCode.OK, (await GetMeAsync(second)).Status);
    }

    [Fact]
    public async Task SignedToken_IsAccepted()
    {
        // Kontrola za test ispod: isti pomoćnik s ispravnim vrijednostima pravi token koji prolazi.
        Assert.Equal(HttpStatusCode.OK, (await GetMeAsync(CreateToken())).Status);
    }

    public static TheoryData<string, string?> RejectedTokens => new()
    {
        { "bez tokena", null },
        { "istekao", CreateToken(expiresInMinutes: -1) },
        { "pogrešan potpis", CreateToken(key: "drugi-kljuc-drugi-kljuc-drugi-kljuc-1") },
        { "pogrešan issuer", CreateToken(issuer: "neko-drugi") },
        { "pogrešan audience", CreateToken(audience: "neko-drugi") },
        { "bez ispravnog jti", CreateToken(tokenId: "nije-guid") },
        { "nepostojeći korisnik", CreateToken(userId: "9999") },
    };

    [Theory]
    [MemberData(nameof(RejectedTokens))]
    public async Task InvalidToken_Returns401WithErrorBody(string reason, string? token)
    {
        using var response = await SendAsync(HttpMethod.Get, "/users/me", token);

        Assert.True(response.StatusCode == HttpStatusCode.Unauthorized, reason);
        Assert.True(response.Headers.Contains(ExceptionMiddleware.CorrelationIdHeader));
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(AuthenticationRegistration.UnauthorizedMessage, body.GetProperty("message").GetString());
    }

    private static Dictionary<string, object> ValidRegistration(string username) => new()
    {
        ["firstName"] = "Ana",
        ["lastName"] = "Anić",
        ["username"] = username,
        ["email"] = $"{username}@example.com",
        ["phone"] = "+387 61 123 456",
        ["password"] = "Lozinka1",
        ["confirmPassword"] = "Lozinka1",
    };

    private static string CreateToken(
        string key = ApiFixture.JwtKey, string issuer = ApiFixture.JwtIssuer, string audience = ApiFixture.JwtAudience,
        string? tokenId = null, string userId = "1", int expiresInMinutes = 5) =>
        new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
        {
            Issuer = issuer,
            Audience = audience,
            NotBefore = DateTime.UtcNow.AddMinutes(-10),
            Expires = DateTime.UtcNow.AddMinutes(expiresInMinutes),
            SigningCredentials = new SigningCredentials(
                new SymmetricSecurityKey(Encoding.UTF8.GetBytes(key)), SecurityAlgorithms.HmacSha256),
            Claims = new Dictionary<string, object>
            {
                [JwtRegisteredClaimNames.Sub] = userId,
                [JwtRegisteredClaimNames.Jti] = tokenId ?? Guid.NewGuid().ToString(),
                [JwtTokenService.RoleClaim] = AppRoles.User,
            },
        });

    private static string Token(JsonElement body) => body.GetProperty("token").GetString()!;

    private static string? FieldError(JsonElement body, string field) =>
        body.GetProperty("errors").GetProperty(field)[0].GetString();

    private Task<(HttpStatusCode Status, JsonElement Body)> LoginAsync(string login, string password, string clientApp) =>
        PostAsync("/auth/login", new { usernameOrEmail = login, password, clientApp });

    private async Task<(HttpStatusCode Status, JsonElement Body)> PostAsync(string path, object request)
    {
        using var response = await _client.PostAsJsonAsync(path, request);
        return (response.StatusCode, await response.Content.ReadFromJsonAsync<JsonElement>());
    }

    private async Task<(HttpStatusCode Status, JsonElement Body)> GetMeAsync(string token)
    {
        using var response = await SendAsync(HttpMethod.Get, "/users/me", token);
        return (response.StatusCode, await response.Content.ReadFromJsonAsync<JsonElement>());
    }

    private async Task<HttpResponseMessage> SendAsync(HttpMethod method, string path, string? token)
    {
        using var request = new HttpRequestMessage(method, path);
        if (token is not null)
        {
            request.Headers.Authorization = new("Bearer", token);
        }

        return await _client.SendAsync(request);
    }
}
