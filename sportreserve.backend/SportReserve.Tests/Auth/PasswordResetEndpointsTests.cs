using System.Net;
using System.Net.Http.Json;
using System.Text.Json;

namespace SportReserve.Tests.Auth;

public class PasswordResetEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string OldPassword = "Lozinka1";
    private const string NewPassword = "NovaLozinka1";

    [Fact]
    public async Task ForgotThenReset_NewPasswordWorksAndOldDoesNot()
    {
        await RegisterAsync("zaboravna");
        var publishedBefore = fixture.Publisher.Messages.Count;

        var forgot = await PostAsync("/auth/forgot-password", new { email = "zaboravna@example.com" });
        Assert.Equal(HttpStatusCode.OK, forgot.Status);
        var message = Assert.Single(fixture.Publisher.Messages.Skip(publishedBefore));
        Assert.DoesNotContain(message.ResetCode!, forgot.Body.GetRawText());

        var reset = await ResetAsync("zaboravna@example.com", message.ResetCode!);
        Assert.Equal(HttpStatusCode.OK, reset.Status);
        Assert.Equal("Lozinka je promijenjena. Prijavite se novom lozinkom.", reset.Body.GetProperty("message").GetString());

        Assert.Equal(HttpStatusCode.OK, await LoginAsync("zaboravna", NewPassword));
        Assert.Equal(HttpStatusCode.BadRequest, await LoginAsync("zaboravna", OldPassword));
    }

    [Fact]
    public async Task Forgot_ExistingUnknownAndInactiveAccount_AreIndistinguishable()
    {
        await RegisterAsync("postojeca");

        var existing = await PostAsync("/auth/forgot-password", new { email = "postojeca@example.com" });
        var unknown = await PostAsync("/auth/forgot-password", new { email = "ne.postoji@example.com" });
        var inactive = await PostAsync("/auth/forgot-password", new { email = "neaktivan@example.com" });

        Assert.Equal(HttpStatusCode.OK, existing.Status);
        Assert.Equal(existing.Status, unknown.Status);
        Assert.Equal(existing.Status, inactive.Status);
        Assert.Equal(existing.Body.GetRawText(), unknown.Body.GetRawText());
        Assert.Equal(existing.Body.GetRawText(), inactive.Body.GetRawText());
    }

    [Fact]
    public async Task Reset_WrongCodeAndUnknownAccount_AreIndistinguishable()
    {
        await RegisterAsync("pogresan.kod");
        await PostAsync("/auth/forgot-password", new { email = "pogresan.kod@example.com" });
        var code = fixture.Publisher.Messages.Last().ResetCode;

        var wrongCode = await ResetAsync("pogresan.kod@example.com", code == "000000" ? "111111" : "000000");
        var unknown = await ResetAsync("ne.postoji@example.com", "000000");

        Assert.Equal(HttpStatusCode.BadRequest, wrongCode.Status);
        Assert.Equal(HttpStatusCode.BadRequest, unknown.Status);
        Assert.Equal(wrongCode.Body.GetRawText(), unknown.Body.GetRawText());
        Assert.False(wrongCode.Body.TryGetProperty("errors", out var errors) && errors.ValueKind != JsonValueKind.Null);
    }

    [Theory]
    [InlineData("email", "", "Email je obavezan.")]
    [InlineData("email", "nije-email", "Email mora biti u formatu ime@domena.ba.")]
    [InlineData("code", "", "Kod je obavezan.")]
    [InlineData("code", "12345", "Kod ima tačno 6 cifara.")]
    [InlineData("code", "12a456", "Kod ima tačno 6 cifara.")]
    [InlineData("newPassword", "", "Nova lozinka je obavezna.")]
    [InlineData("newPassword", "samoslova", "Lozinka mora imati 8 do 100 znakova, bar jedno slovo i bar jedan broj.")]
    [InlineData("confirmPassword", "Drugacija1", "Lozinke se ne podudaraju.")]
    public async Task Reset_InvalidField_ReturnsMessageForThatField(string field, string value, string message)
    {
        var request = new Dictionary<string, string>
        {
            ["email"] = "mobile@example.com",
            ["code"] = "123456",
            ["newPassword"] = NewPassword,
            ["confirmPassword"] = NewPassword,
            [field] = value,
        };

        var (status, body) = await PostAsync("/auth/reset-password", request);

        Assert.Equal(HttpStatusCode.BadRequest, status);
        Assert.Equal(message, body.GetProperty("errors").GetProperty(field)[0].GetString());
    }

    [Fact]
    public async Task Forgot_InvalidEmail_ReturnsFieldError()
    {
        var (status, body) = await PostAsync("/auth/forgot-password", new { email = "nije-email" });

        Assert.Equal(HttpStatusCode.BadRequest, status);
        Assert.Equal("Email mora biti u formatu ime@domena.ba.", body.GetProperty("errors").GetProperty("email")[0].GetString());
    }

    private async Task RegisterAsync(string username)
    {
        var (status, _) = await PostAsync("/auth/register", new
        {
            firstName = "Ana",
            lastName = "Anić",
            username,
            email = $"{username}@example.com",
            phone = "061 123 456",
            password = OldPassword,
            confirmPassword = OldPassword,
        });
        Assert.Equal(HttpStatusCode.Created, status);
    }

    private Task<(HttpStatusCode Status, JsonElement Body)> ResetAsync(string email, string code) =>
        PostAsync("/auth/reset-password", new { email, code, newPassword = NewPassword, confirmPassword = NewPassword });

    private async Task<HttpStatusCode> LoginAsync(string username, string password) =>
        (await PostAsync("/auth/login", new { usernameOrEmail = username, password, clientApp = "Mobile" })).Status;

    private async Task<(HttpStatusCode Status, JsonElement Body)> PostAsync(string path, object request)
    {
        using var response = await fixture.Client.PostAsJsonAsync(path, request);
        return (response.StatusCode, await response.Content.ReadFromJsonAsync<JsonElement>());
    }
}
