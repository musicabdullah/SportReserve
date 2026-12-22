using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Facilities;

public sealed class CourtScheduleBlockEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>, IAsyncLifetime
{
    private static readonly TimeZoneInfo Sarajevo = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    private readonly DateOnly _tomorrow =
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Sarajevo)).AddDays(1);

    private Court _court = null!;
    private int _reasonId;

    // Baza fixturea je zajednička za sve testove klase, pa se objekat, teren i razlog prave samo jednom.
    public async Task InitializeAsync()
    {
        await using var context = fixture.CreateContext();
        var existing = await context.Courts.FirstOrDefaultAsync();
        if (existing is not null)
        {
            _court = existing;
            _reasonId = await context.BlockReasons.Select(reason => reason.Id).FirstAsync();
            return;
        }

        var data = new FacilityTestData(context);
        var facility = await data.FacilityAsync("SC Neretva", await data.CityAsync("Mostar"));
        _court = await data.CourtAsync(facility, await data.SportAsync("Tenis"));
        _reasonId = (await data.BlockReasonAsync("Održavanje")).Id;
    }

    public Task DisposeAsync() => Task.CompletedTask;

    [Fact]
    public async Task Schedule_IsCreatedWithDayAsName_AndOverlapIsBadRequestOnField()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var created = await admin.PostAsJsonAsync(
            "/court-schedules", new { courtId = _court.Id, dayOfWeek = "Monday", startTime = "08:00", endTime = "12:00" });
        using var overlapping = await admin.PostAsJsonAsync(
            "/court-schedules", new { courtId = _court.Id, dayOfWeek = "Monday", startTime = "11:00", endTime = "14:00" });
        var list = await admin.GetFromJsonAsync<JsonElement>($"/court-schedules?courtId={_court.Id}");

        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var body = await created.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Monday", body.GetProperty("dayOfWeek").GetString());
        Assert.Equal("08:00:00", body.GetProperty("startTime").GetString());
        await AssertFieldErrorAsync(overlapping, "startTime", "Interval se preklapa s postojećim intervalom 08:00–12:00 (ponedjeljak).");
        Assert.Equal(1, list.GetProperty("totalCount").GetInt32());
    }

    [Fact]
    public async Task Schedule_WithEndBeforeStart_IsBadRequestOnEndTime()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync(
            "/court-schedules", new { courtId = _court.Id, dayOfWeek = "Tuesday", startTime = "12:00", endTime = "08:00" });

        await AssertFieldErrorAsync(response, "endTime", "Vrijeme početka mora biti prije vremena kraja.");
    }

    [Fact]
    public async Task Block_OverReservation_IsConflictWithReservations_AndFreeTimeIsCreatedThenRemoved()
    {
        // Broj rezervacije iz FacilityTestData je jedinstven samo unutar jedne instance, pa rezervaciju pravi samo ovaj test.
        await using (var context = fixture.CreateContext())
        {
            var startUtc = TimeZoneInfo.ConvertTimeToUtc(_tomorrow.ToDateTime(new TimeOnly(10, 0)), Sarajevo);
            await new FacilityTestData(context).ReservationAsync(_court, ReservationStatusCodes.Confirmed, startUtc, holdsSlot: true);
        }

        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");
        var date = _tomorrow.ToString("yyyy-MM-dd");

        using var conflict = await admin.PostAsJsonAsync("/court-blocks", new
        {
            courtId = _court.Id, date, startTime = "09:00", endTime = "12:00", blockReasonId = _reasonId,
        });
        using var created = await admin.PostAsJsonAsync("/court-blocks", new
        {
            courtId = _court.Id, date, startTime = "14:00", endTime = "16:00", blockReasonId = _reasonId, note = "Servis",
        });
        var id = (await created.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32();
        var list = await admin.GetFromJsonAsync<JsonElement>($"/court-blocks?courtId={_court.Id}&dateFrom={date}&dateTo={date}");
        using var deleted = await admin.DeleteAsync($"/court-blocks/{id}");

        Assert.Equal(HttpStatusCode.Conflict, conflict.StatusCode);
        var reservation = (await conflict.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("reservations")[0];
        Assert.StartsWith("SR-TEST-", reservation.GetProperty("reservationNumber").GetString());
        Assert.Equal("Test Korisnik", reservation.GetProperty("userFullName").GetString());
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        Assert.Equal(1, list.GetProperty("totalCount").GetInt32());
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
    }

    private static async Task AssertFieldErrorAsync(HttpResponseMessage response, string field, string message)
    {
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal(message, body.GetProperty("errors").GetProperty(field)[0].GetString());
    }
}
