using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Users;

public class AdminUserEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    // Keš statusa računa traje 30 s, pa test dokazuje i da ga deaktivacija i aktivacija odmah poništavaju.
    [Fact]
    public async Task Deactivation_StopsTokenAndLogin_ActivationRestoresLogin()
    {
        var userId = await UserIdAsync("mobile");
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");
        Assert.Equal(HttpStatusCode.OK, await StatusAsync(mobile, "/users/me"));

        using var deactivate = await admin.PostAsync($"/users/{userId}/deactivate", null);

        Assert.Equal(HttpStatusCode.OK, deactivate.StatusCode);
        Assert.False((await deactivate.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("isActive").GetBoolean());
        Assert.Equal(HttpStatusCode.Unauthorized, await StatusAsync(mobile, "/users/me"));
        using var login = await fixture.Client.PostAsJsonAsync(
            "/auth/login", new { usernameOrEmail = "mobile", password = SqliteTestDatabase.Password, clientApp = "Mobile" });
        Assert.Equal(HttpStatusCode.Forbidden, login.StatusCode);

        using var activate = await admin.PostAsync($"/users/{userId}/activate", null);

        Assert.Equal(HttpStatusCode.OK, activate.StatusCode);
        using var again = await fixture.CreateClientAsync("mobile", "Mobile");
        Assert.Equal(HttpStatusCode.OK, await StatusAsync(again, "/users/me"));
    }

    [Fact]
    public async Task List_ReturnsPageWithoutSensitiveData()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        var page = await admin.GetFromJsonAsync<JsonElement>("/users?fts=neaktivan&isActive=false");

        var user = Assert.Single(page.GetProperty("items").EnumerateArray());
        Assert.Equal("neaktivan@example.com", user.GetProperty("email").GetString());
        Assert.False(user.GetProperty("hasImage").GetBoolean());
        Assert.DoesNotContain(user.EnumerateObject(), property => property.Name.Contains("password", StringComparison.OrdinalIgnoreCase));
    }

    [Theory]
    [InlineData("GET", "/users")]
    [InlineData("GET", "/users/1")]
    [InlineData("POST", "/users/1/deactivate")]
    [InlineData("POST", "/users/1/activate")]
    public async Task User_CannotManageUsers(string method, string path)
    {
        // Drugi korisnik, jer "mobile" u drugom testu ove klase privremeno gubi pristup.
        using var register = await fixture.Client.PostAsJsonAsync("/auth/register", new
        {
            firstName = "Obični", lastName = "Korisnik", username = $"u{Guid.NewGuid():N}"[..20],
            email = $"{Guid.NewGuid():N}@example.com", phone = "061 000 000", password = "lozinka1", confirmPassword = "lozinka1",
        });
        register.EnsureSuccessStatusCode();
        var token = (await register.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("token").GetString();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        request.Headers.Authorization = new("Bearer", token);

        using var response = await fixture.Client.SendAsync(request);

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
    }

    private async Task<int> UserIdAsync(string username)
    {
        await using var context = fixture.CreateContext();
        return await context.Users.Where(user => user.Username == username).Select(user => user.Id).SingleAsync();
    }

    private static async Task<HttpStatusCode> StatusAsync(HttpClient client, string path)
    {
        using var response = await client.GetAsync(path);
        return response.StatusCode;
    }
}
