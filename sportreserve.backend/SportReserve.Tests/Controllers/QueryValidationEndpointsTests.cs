using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.API.Controllers;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Controllers;

public class QueryValidationEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string AdminReservations = "/admin/reservations";
    private const string CourtBlocks = "/court-blocks";
    private const string Activity = "/users/me/activity";
    private const string Dashboard = "/admin/dashboard";

    public static TheoryData<string> PeriodRoutes => [AdminReservations, CourtBlocks, Activity, Dashboard];

    // Dashboard traži oba datuma, a liste primaju i samo jedan.
    public static TheoryData<string> OpenPeriodRoutes => [AdminReservations, CourtBlocks, Activity];

    [Theory]
    [MemberData(nameof(PeriodRoutes))]
    public async Task ReversedPeriod_IsRejected(string route) =>
        await AssertFieldErrorAsync(
            $"{route}?dateFrom=2026-03-02&dateTo=2026-03-01", "dateTo", "Datum \"do\" ne može biti prije datuma \"od\".");

    [Theory]
    [MemberData(nameof(PeriodRoutes))]
    public async Task LastPossibleDate_IsRejected(string route) =>
        await AssertFieldErrorAsync($"{route}?dateFrom=9999-12-01&dateTo=9999-12-31", "dateTo", "Datum nije ispravan.");

    [Theory]
    [MemberData(nameof(OpenPeriodRoutes))]
    public async Task LastPossibleDate_WithoutStart_IsRejected(string route) =>
        await AssertFieldErrorAsync($"{route}?dateTo=9999-12-31", "dateTo", "Datum nije ispravan.");

    [Theory]
    [MemberData(nameof(OpenPeriodRoutes))]
    public async Task SingleDateAndLongPeriod_AreAccepted(string route)
    {
        using var client = await CreateClientAsync(route);

        foreach (var query in new[] { "dateFrom=0001-01-01", "dateTo=2026-03-01", "dateFrom=2020-01-01&dateTo=2030-01-01" })
        {
            using var response = await client.GetAsync($"{route}?{query}");
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        }
    }

    [Theory]
    [InlineData("/courts/1/slots?date=abc", "date")]
    [InlineData($"{AdminReservations}?dateFrom=abc", "dateFrom")]
    [InlineData($"{AdminReservations}?courtId=99999999999", "courtId")]
    [InlineData("/facilities/public?cityId=abc", "cityId")]
    [InlineData("/reservations?tab=9", "tab")]
    [InlineData("/cities?isActive=mozda", "isActive")]
    [InlineData("/cities?page=", "page")]
    public async Task UnreadableQueryValue_ReturnsBosnianMessage(string url, string field) =>
        await AssertFieldErrorAsync(url, field, ControllersRegistration.InvalidValueMessage);

    private async Task AssertFieldErrorAsync(string url, string field, string message)
    {
        using var client = await CreateClientAsync(url);

        using var response = await client.GetAsync(url);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var error = Assert.Single(body.GetProperty("errors").EnumerateObject());
        Assert.Equal(field, error.Name);
        Assert.Equal(message, Assert.Single(error.Value.EnumerateArray()).GetString());
    }

    private Task<HttpClient> CreateClientAsync(string url) =>
        url.StartsWith("/admin", StringComparison.Ordinal) || url.StartsWith(CourtBlocks, StringComparison.Ordinal)
            ? fixture.CreateClientAsync("desktop", "Desktop")
            : fixture.CreateClientAsync("mobile", "Mobile");
}
