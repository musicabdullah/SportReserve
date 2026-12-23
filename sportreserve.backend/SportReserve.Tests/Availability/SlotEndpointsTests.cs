using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Auth;
using SportReserve.Tests.Facilities;

namespace SportReserve.Tests.Availability;

public sealed class SlotEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>, IAsyncLifetime
{
    private static readonly TimeZoneInfo Sarajevo = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    private readonly DateOnly _tomorrow =
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Sarajevo)).AddDays(1);

    private Court _court = null!;
    private Court _inactiveCourt = null!;

    // Baza fixturea je zajednička za sve testove klase, pa se podaci prave samo jednom.
    public async Task InitializeAsync()
    {
        await using var context = fixture.CreateContext();
        var existing = await context.Courts.OrderBy(court => court.Id).ToListAsync();
        if (existing.Count > 0)
        {
            (_court, _inactiveCourt) = (existing[0], existing[1]);
            return;
        }

        var data = new FacilityTestData(context);
        var facility = await data.FacilityAsync("SC Neretva", await data.CityAsync("Mostar"));
        var sport = await data.SportAsync("Tenis");
        _court = await data.CourtAsync(facility, sport);
        _inactiveCourt = await data.CourtAsync(facility, sport, isActive: false, name: "Teren 2");

        foreach (var court in new[] { _court, _inactiveCourt })
        {
            context.CourtSchedules.Add(new CourtSchedule
            {
                CourtId = court.Id, DayOfWeek = _tomorrow.DayOfWeek, StartTime = new TimeOnly(8, 0), EndTime = new TimeOnly(12, 0),
            });
        }

        context.CourtBlocks.Add(new CourtBlock
        {
            CourtId = _court.Id,
            Date = _tomorrow,
            StartTime = new TimeOnly(11, 0),
            EndTime = new TimeOnly(12, 0),
            BlockReason = await data.BlockReasonAsync("Održavanje"),
        });
        await context.SaveChangesAsync();

        await data.ReservationAsync(_court, ReservationStatusCodes.Pending, LocalToUtc(_tomorrow, 9), holdsSlot: true);
        await data.ReservationAsync(_court, ReservationStatusCodes.Cancelled, LocalToUtc(_tomorrow, 10), holdsSlot: false);
    }

    public Task DisposeAsync() => Task.CompletedTask;

    [Fact]
    public async Task User_GetsSlotsWithStatusAsTextAndUtcTimes()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        var slots = await mobile.GetFromJsonAsync<JsonElement>($"/courts/{_court.Id}/slots?date={_tomorrow:yyyy-MM-dd}");

        Assert.Equal(
            ["Free", "Booked", "Free", "Blocked"],
            slots.EnumerateArray().Select(slot => slot.GetProperty("status").GetString()));
        var first = slots[0];
        Assert.Equal(LocalToUtc(_tomorrow, 8), first.GetProperty("startUtc").GetDateTime().ToUniversalTime());
        Assert.EndsWith("Z", first.GetProperty("startUtc").GetString());
        Assert.Equal(50m, first.GetProperty("price").GetDecimal());
    }

    [Fact]
    public async Task Admin_CanAlsoReadSlots()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.GetAsync($"/courts/{_court.Id}/slots?date={_tomorrow:yyyy-MM-dd}");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    [Fact]
    public async Task WithoutToken_IsUnauthorized()
    {
        using var response = await fixture.Client.GetAsync($"/courts/{_court.Id}/slots?date={_tomorrow:yyyy-MM-dd}");

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task UnknownCourt_IsNotFound()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.GetAsync($"/courts/999999/slots?date={_tomorrow:yyyy-MM-dd}");
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Equal("Teren ne postoji.", body.GetProperty("message").GetString());
    }

    [Fact]
    public async Task MissingDate_IsBadRequestOnDate()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.GetAsync($"/courts/{_court.Id}/slots");

        await AssertDateErrorAsync(response, "Datum je obavezan.");
    }

    [Fact]
    public async Task DateBeyondThirtyDays_IsBadRequestOnDate()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.GetAsync($"/courts/{_court.Id}/slots?date={_tomorrow.AddDays(30):yyyy-MM-dd}");

        await AssertDateErrorAsync(response, "Termini se mogu pregledati najviše 30 dana unaprijed.");
    }

    [Fact]
    public async Task InactiveCourt_HasNoSlots()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        var slots = await mobile.GetFromJsonAsync<JsonElement>($"/courts/{_inactiveCourt.Id}/slots?date={_tomorrow:yyyy-MM-dd}");

        Assert.Equal(0, slots.GetArrayLength());
    }

    private static async Task AssertDateErrorAsync(HttpResponseMessage response, string message)
    {
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal(message, body.GetProperty("errors").GetProperty("date")[0].GetString());
    }

    private static DateTime LocalToUtc(DateOnly date, int hour) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(new TimeOnly(hour, 0)), Sarajevo);
}
