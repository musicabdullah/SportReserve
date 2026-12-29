using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Reports;

public class ReportEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string BySport = "/admin/reports/reservations-by-sport";
    private const string ByFacility = "/admin/reports/value-by-facility";

    [Theory]
    [InlineData(BySport)]
    [InlineData(ByFacility)]
    public async Task Anonymous_IsUnauthorized_AndUserIsForbidden(string path)
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var anonymous = await fixture.Client.GetAsync(path);
        using var user = await mobile.GetAsync(path);

        Assert.Equal(HttpStatusCode.Unauthorized, anonymous.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, user.StatusCode);
    }

    [Theory]
    [InlineData(BySport, "totalCount")]
    [InlineData(ByFacility, "totalValue")]
    public async Task Administrator_GetsReport(string path, string total)
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        var report = await admin.GetFromJsonAsync<JsonElement>($"{path}?dateFrom=2026-03-01&dateTo=2026-03-31&cityId=1");

        Assert.Equal("2026-03-01", report.GetProperty("dateFrom").GetString());
        Assert.Equal("2026-03-31", report.GetProperty("dateTo").GetString());
        Assert.Equal(0, report.GetProperty("rows").GetArrayLength());
        Assert.Equal(0m, report.GetProperty(total).GetDecimal());
    }

    [Theory]
    [InlineData(BySport)]
    [InlineData(ByFacility)]
    public async Task InvalidPeriod_IsRejected(string path)
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.GetAsync($"{path}?dateFrom=2026-01-01&dateTo=2027-01-02");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(
            "Period može imati najviše 366 dana.",
            error.GetProperty("errors").GetProperty("dateTo")[0].GetString());
    }
}
