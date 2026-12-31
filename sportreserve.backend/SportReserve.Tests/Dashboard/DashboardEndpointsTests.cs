using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Dashboard;

public class DashboardEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string Path = "/admin/dashboard";

    [Fact]
    public async Task Anonymous_IsUnauthorized_AndUserIsForbidden()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var anonymous = await fixture.Client.GetAsync(Path);
        using var user = await mobile.GetAsync(Path);

        Assert.Equal(HttpStatusCode.Unauthorized, anonymous.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, user.StatusCode);
    }

    [Fact]
    public async Task Administrator_GetsDashboardForLongestPeriod()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        var dashboard = await admin.GetFromJsonAsync<JsonElement>($"{Path}?dateFrom=2026-01-01&dateTo=2027-01-01");

        Assert.Equal("2026-01-01", dashboard.GetProperty("dateFrom").GetString());
        Assert.Equal(366, dashboard.GetProperty("reservationsByDay").GetArrayLength());
        Assert.Equal(0, dashboard.GetProperty("facilityCount").GetInt32());
        Assert.Equal(2, dashboard.GetProperty("userCount").GetInt32());
    }

    [Theory]
    [InlineData("dateFrom=2026-03-01", "Datum od i datum do se zadaju zajedno.")]
    [InlineData("dateTo=2026-03-01", "Datum od i datum do se zadaju zajedno.")]
    [InlineData("dateFrom=2026-03-02&dateTo=2026-03-01", "Datum \"do\" ne može biti prije datuma \"od\".")]
    [InlineData("dateFrom=2026-01-01&dateTo=2027-01-02", "Period može imati najviše 366 dana.")]
    [InlineData("dateFrom=9999-12-01&dateTo=9999-12-31", "Datum nije ispravan.")]
    public async Task InvalidPeriod_IsRejected(string query, string message)
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.GetAsync($"{Path}?{query}");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(message, error.GetProperty("errors").GetProperty("dateTo")[0].GetString());
    }
}
