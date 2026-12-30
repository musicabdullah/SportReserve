using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Reference;

public class ReferenceEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    public static TheoryData<string> Routes =>
    [
        "/cities", "/sports", "/surface-types", "/court-types", "/reservation-statuses", "/cancellation-reasons",
        "/block-reasons", "/roles",
    ];

    [Theory]
    [MemberData(nameof(Routes))]
    public async Task User_GetsForbiddenOnWrite(string route)
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");
        var body = new { name = "Novi zapis", postalCode = "88000", color = "#475569" };

        using var insert = await user.PostAsJsonAsync(route, body);
        using var update = await user.PutAsJsonAsync($"{route}/1", body);
        using var delete = await user.DeleteAsync($"{route}/1");

        Assert.Equal(HttpStatusCode.Forbidden, insert.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, update.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, delete.StatusCode);
    }

    [Theory]
    [MemberData(nameof(Routes))]
    public async Task Anonymous_GetsUnauthorized(string route)
    {
        using var response = await fixture.Client.GetAsync(route);

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task User_ReadsOnlyActive_AdminReadsInactive()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");
        using var insert = await admin.PostAsJsonAsync("/sports", new { name = "Kriket", isActive = false });
        Assert.Equal(HttpStatusCode.Created, insert.StatusCode);

        var forUser = await user.GetFromJsonAsync<JsonElement>("/sports?isActive=false");
        var forAdmin = await admin.GetFromJsonAsync<JsonElement>("/sports?isActive=false");

        Assert.DoesNotContain("Kriket", Names(forUser));
        Assert.All(forUser.GetProperty("items").EnumerateArray(), item => Assert.True(item.GetProperty("isActive").GetBoolean()));
        Assert.Contains("Kriket", Names(forAdmin));
    }

    [Fact]
    public async Task Roles_AreReadOnlyByAdmin()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var forUser = await user.GetAsync("/roles");
        var forAdmin = await admin.GetFromJsonAsync<JsonElement>("/roles");

        Assert.Equal(HttpStatusCode.Forbidden, forUser.StatusCode);
        Assert.Equal(["Administrator", "Korisnik"], Names(forAdmin));
    }

    [Fact]
    public async Task Insert_DuplicateName_ReturnsFieldError()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");
        using var first = await admin.PostAsJsonAsync("/cities", new { name = "Mostar", postalCode = "88000" });
        Assert.Equal(HttpStatusCode.Created, first.StatusCode);

        using var second = await admin.PostAsJsonAsync("/cities", new { name = "Mostar", postalCode = "88000" });

        Assert.Equal(HttpStatusCode.BadRequest, second.StatusCode);
        var body = await second.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Grad Mostar već postoji.", body.GetProperty("errors").GetProperty("name")[0].GetString());
    }

    [Theory]
    [InlineData("8800")]
    [InlineData("880001")]
    [InlineData("88A00")]
    [InlineData("88000\n")]
    public async Task Insert_CityWithInvalidPostalCode_ReturnsFieldError(string postalCode)
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync("/cities", new { name = "Livno", postalCode });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Poštanski broj ima tačno 5 cifara.", body.GetProperty("errors").GetProperty("postalCode")[0].GetString());
    }

    [Fact]
    public async Task Insert_StatusWithInvalidColor_ReturnsFieldError()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync("/reservation-statuses", new { name = "Nije se pojavio", color = "crvena" });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Boja mora biti u obliku #RRGGBB.", body.GetProperty("errors").GetProperty("color")[0].GetString());
    }

    [Fact]
    public async Task List_FtsOverMaxLength_ReturnsFieldError()
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await user.GetAsync($"/cities?fts={new string('a', 101)}");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Pretraga može imati najviše 100 znakova.", body.GetProperty("errors").GetProperty("fts")[0].GetString());
    }

    private static string[] Names(JsonElement page) =>
        page.GetProperty("items").EnumerateArray().Select(item => item.GetProperty("name").GetString()!).ToArray();
}
