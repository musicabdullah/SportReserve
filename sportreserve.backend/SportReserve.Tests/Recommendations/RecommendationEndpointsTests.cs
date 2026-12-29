using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Recommendations;

public class RecommendationEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string Path = "/recommendations";

    [Fact]
    public async Task Anonymous_IsUnauthorized_AndAdministratorIsForbidden()
    {
        using var desktop = await fixture.CreateClientAsync("desktop", "Desktop");

        using var anonymous = await fixture.Client.GetAsync(Path);
        using var admin = await desktop.GetAsync(Path);

        Assert.Equal(HttpStatusCode.Unauthorized, anonymous.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, admin.StatusCode);
    }

    [Theory]
    [InlineData("")]
    [InlineData("?take=1")]
    [InlineData("?take=10")]
    public async Task User_GetsList(string query)
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        var recommendations = await mobile.GetFromJsonAsync<JsonElement>(Path + query);

        Assert.Equal(JsonValueKind.Array, recommendations.ValueKind);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(11)]
    public async Task InvalidTake_IsRejected(int take)
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.GetAsync($"{Path}?take={take}");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Broj preporuka mora biti između 1 i 10.", error.GetProperty("errors").GetProperty("take")[0].GetString());
    }
}
