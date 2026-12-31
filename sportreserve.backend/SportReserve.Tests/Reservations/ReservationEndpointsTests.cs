using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;
using SportReserve.Tests.Facilities;
using static SportReserve.Tests.Reservations.ReservationTestContext;

namespace SportReserve.Tests.Reservations;

public sealed class ReservationEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>, IAsyncLifetime
{
    private static readonly DateOnly Tomorrow = Today.AddDays(1);

    private Court _court = null!;

    // Baza fixturea je zajednička za sve testove klase, pa se podaci prave samo jednom, a testovi koriste različite termine.
    public async Task InitializeAsync()
    {
        await using var context = fixture.CreateContext();
        var existing = await context.Courts.FirstOrDefaultAsync();
        if (existing is not null)
        {
            _court = existing;
            return;
        }

        foreach (var code in new[]
        {
            ReservationStatusCodes.Pending, ReservationStatusCodes.Confirmed, ReservationStatusCodes.Completed, ReservationStatusCodes.Cancelled,
        })
        {
            context.ReservationStatuses.Add(new ReservationStatus { Name = code, Code = code, Color = "#475569", IsSystem = true });
        }

        await context.SaveChangesAsync();
        var data = new FacilityTestData(context);
        _court = await data.CourtAsync(await data.FacilityAsync("SC Neretva", await data.CityAsync("Mostar")), await data.SportAsync("Tenis"));
        context.CourtSchedules.Add(new CourtSchedule
        {
            CourtId = _court.Id, DayOfWeek = Tomorrow.DayOfWeek, StartTime = new TimeOnly(8, 0), EndTime = new TimeOnly(22, 0),
        });
        await context.SaveChangesAsync();
        await data.ReservationAsync(_court, ReservationStatusCodes.Confirmed, LocalToUtc(Tomorrow, 14), holdsSlot: true);

        // Lista bez filtera statusa prikazuje samo rezervacije koje su bile potvrđene.
        await context.Reservations.ExecuteUpdateAsync(
            setters => setters.SetProperty(reservation => reservation.ConfirmedAt, DateTime.UtcNow));
    }

    public Task DisposeAsync() => Task.CompletedTask;

    [Fact]
    public async Task User_HoldsConfirmsAndCancels()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");
        var published = fixture.Publisher.Messages.Count;

        using var hold = await mobile.PostAsJsonAsync("/reservations", new { courtId = _court.Id, startUtc = LocalToUtc(Tomorrow, 10) });
        Assert.Equal(HttpStatusCode.Created, hold.StatusCode);
        var held = await hold.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Pending", held.GetProperty("statusCode").GetString());
        Assert.StartsWith($"R-{CurrentYear}-", held.GetProperty("reservationNumber").GetString());
        var id = held.GetProperty("id").GetInt32();

        using var confirm = await mobile.PostAsJsonAsync($"/reservations/{id}/confirm", new { note = "Donosim lopte" });
        Assert.Equal(HttpStatusCode.OK, confirm.StatusCode);
        var confirmed = await confirm.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Confirmed", confirmed.GetProperty("statusCode").GetString());
        Assert.Equal("User", confirmed.GetProperty("history")[1].GetProperty("actor").GetString());

        var list = await mobile.GetFromJsonAsync<JsonElement>("/reservations?tab=Upcoming");
        Assert.Contains(list.GetProperty("items").EnumerateArray(), item => item.GetProperty("id").GetInt32() == id);

        using var cancel = await mobile.PostAsJsonAsync($"/reservations/{id}/cancel", new { });
        Assert.Equal(HttpStatusCode.OK, cancel.StatusCode);
        Assert.Equal("Cancelled", (await cancel.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("statusCode").GetString());

        Assert.Equal(
            [EmailType.ReservationConfirmed, EmailType.ReservationCancelled],
            fixture.Publisher.Messages.Skip(published).Where(message => message.ReservationId == id).Select(message => message.Type));
    }

    [Fact]
    public async Task Hold_BookedSlot_Returns409WithMessage()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.PostAsJsonAsync("/reservations", new { courtId = _court.Id, startUtc = LocalToUtc(Tomorrow, 14) });

        Assert.Equal(HttpStatusCode.Conflict, response.StatusCode);
        Assert.Equal(ReservationService.SlotTakenMessage, (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("message").GetString());
    }

    [Fact]
    public async Task Hold_EmptyBody_Returns400WithFieldErrors()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.PostAsJsonAsync("/reservations", new { });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var errors = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors");
        Assert.Equal("Teren je obavezan.", errors.GetProperty("courtId")[0].GetString());
        Assert.Equal("Početak termina je obavezan.", errors.GetProperty("startUtc")[0].GetString());
    }

    [Fact]
    public async Task MyList_MonthWithoutYear_Returns400()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.GetAsync("/reservations?month=5");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.True((await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors").TryGetProperty("month", out _));
    }

    [Fact]
    public async Task MyList_UnknownTab_Returns400()
    {
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await mobile.GetAsync("/reservations?tab=9");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.True((await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors").TryGetProperty("tab", out _));
    }

    [Theory]
    [InlineData("desktop", "Desktop", "POST", "/reservations")]
    [InlineData("desktop", "Desktop", "GET", "/reservations")]
    [InlineData("desktop", "Desktop", "GET", "/users/me/activity")]
    [InlineData("mobile", "Mobile", "GET", "/admin/reservations")]
    [InlineData("mobile", "Mobile", "POST", "/admin/reservations/1/cancel")]
    public async Task WrongRole_Returns403(string login, string clientApp, string method, string path)
    {
        using var client = await fixture.CreateClientAsync(login, clientApp);

        using var response = await client.SendAsync(new HttpRequestMessage(new HttpMethod(method), path)
        {
            Content = JsonContent.Create(new { courtId = _court.Id, startUtc = LocalToUtc(Tomorrow, 9), cancellationReasonId = 1 }),
        });

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
    }

    [Fact]
    public async Task Admin_ListsReservationsAndUserSeesActivity()
    {
        using var desktop = await fixture.CreateClientAsync("desktop", "Desktop");
        using var mobile = await fixture.CreateClientAsync("mobile", "Mobile");

        var reservations = await desktop.GetFromJsonAsync<JsonElement>("/admin/reservations");
        var activity = await mobile.GetFromJsonAsync<JsonElement>("/users/me/activity");

        Assert.True(reservations.GetProperty("totalCount").GetInt32() >= 1);
        Assert.True(activity.TryGetProperty("summary", out _));
    }
}
