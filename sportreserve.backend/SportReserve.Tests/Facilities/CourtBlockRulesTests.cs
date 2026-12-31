using MapsterMapper;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Facilities;

public sealed class CourtBlockRulesTests : IAsyncLifetime
{
    private static readonly TimeZoneInfo Sarajevo = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    private readonly IMapper _mapper = new Mapper(MappingConfig.Create());
    private readonly DateOnly _tomorrow =
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Sarajevo)).AddDays(1);

    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;
    private FacilityTestData _data = null!;
    private CourtBlockService _service = null!;
    private SportsFacility _facility = null!;
    private Court _court = null!;
    private BlockReason _maintenance = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        _data = new FacilityTestData(_context);
        _service = new CourtBlockService(
            _context, _mapper, Options.Create(new ReservationOptions { HoldMinutes = 10, TimeZone = "Europe/Sarajevo" }));
        _facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        _court = await _data.CourtAsync(_facility, await _data.SportAsync("Tenis"));
        _maintenance = await _data.BlockReasonAsync("Održavanje");
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
    }

    [Fact]
    public async Task Insert_ReturnsNamesOfCourtFacilityAndReason()
    {
        var block = await _service.InsertAsync(Request(_tomorrow, 8, 12), CancellationToken.None);

        Assert.Equal("Teren 1", block.CourtName);
        Assert.Equal(_facility.Id, block.SportsFacilityId);
        Assert.Equal("SC Neretva", block.SportsFacilityName);
        Assert.Equal("Održavanje", block.BlockReasonName);
    }

    [Theory]
    [InlineData(ReservationStatusCodes.Pending)]
    [InlineData(ReservationStatusCodes.Confirmed)]
    public async Task Insert_OverActiveReservation_IsRejectedWithAffectedReservations(string statusCode)
    {
        var startUtc = LocalToUtc(_tomorrow, 10);
        await _data.ReservationAsync(_court, statusCode, startUtc, holdsSlot: true);

        var exception = await Assert.ThrowsAsync<ReservationConflictException>(
            () => _service.InsertAsync(Request(_tomorrow, 8, 12), CancellationToken.None));

        var reservation = Assert.Single(exception.Reservations);
        Assert.Equal("SR-TEST-1", reservation.ReservationNumber);
        Assert.Equal("Test Korisnik", reservation.UserFullName);
        Assert.Equal(startUtc, reservation.StartUtc);
        Assert.Equal(startUtc.AddHours(1), reservation.EndUtc);
        Assert.Equal(
            "Blokada se preklapa s aktivnim rezervacijama (1). Prvo ih otkažite, pa ponovo sačuvajte blokadu.",
            exception.Message);
        Assert.Empty(_context.CourtBlocks);
    }

    [Fact]
    public async Task Insert_NextToReservationOrOverCancelledOne_IsAllowed()
    {
        await _data.ReservationAsync(_court, ReservationStatusCodes.Confirmed, LocalToUtc(_tomorrow, 12), holdsSlot: true);
        await _data.ReservationAsync(_court, ReservationStatusCodes.Cancelled, LocalToUtc(_tomorrow, 9), holdsSlot: false);

        var block = await _service.InsertAsync(Request(_tomorrow, 8, 12), CancellationToken.None);

        Assert.Equal(new TimeOnly(12, 0), block.EndTime);
    }

    [Fact]
    public async Task Insert_InPast_IsRejected()
    {
        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => _service.InsertAsync(Request(_tomorrow.AddDays(-2), 8, 12), CancellationToken.None));

        Assert.Equal(["Blokada ne može početi u prošlosti."], exception.Errors["date"]);
    }

    [Fact]
    public async Task Insert_OverlappingAnotherBlock_IsRejected_AndUpdateDoesNotCollideWithItself()
    {
        var block = await _service.InsertAsync(Request(_tomorrow, 8, 12), CancellationToken.None);

        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => _service.InsertAsync(Request(_tomorrow, 11, 14), CancellationToken.None));
        var updated = await _service.UpdateAsync(block.Id, Request(_tomorrow, 8, 13), CancellationToken.None);

        Assert.Equal([$"Teren već ima blokadu {_tomorrow:d.M.yyyy.} 08:00–12:00."], exception.Errors["startTime"]);
        Assert.Equal(new TimeOnly(13, 0), updated.EndTime);
    }

    [Fact]
    public async Task Insert_WithInactiveReasonOrMissingCourt_ListsEveryField()
    {
        var inactive = await _data.BlockReasonAsync("Turnir", isActive: false);
        var request = Request(_tomorrow, 8, 12);
        request.BlockReasonId = inactive.Id;
        request.CourtId = 999;

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _service.InsertAsync(request, CancellationToken.None));

        Assert.Equal(["blockReasonId", "courtId"], exception.Errors.Keys.Order());
    }

    [Fact]
    public async Task Update_KeepingLaterDeactivatedReason_Succeeds()
    {
        var block = await _service.InsertAsync(Request(_tomorrow, 8, 12), CancellationToken.None);
        _maintenance.IsActive = false;
        await _context.SaveChangesAsync();
        var request = Request(_tomorrow, 8, 12);
        request.Note = "Nova napomena";

        var updated = await _service.UpdateAsync(block.Id, request, CancellationToken.None);

        Assert.Equal("Nova napomena", updated.Note);
    }

    [Fact]
    public async Task UpdateAndDelete_OfStartedBlock_AreRejected()
    {
        var started = new CourtBlock
        {
            CourtId = _court.Id, BlockReasonId = _maintenance.Id, Date = _tomorrow.AddDays(-2),
            StartTime = new TimeOnly(8, 0), EndTime = new TimeOnly(12, 0),
        };
        _context.Add(started);
        await _context.SaveChangesAsync();

        var update = await Assert.ThrowsAsync<BusinessException>(
            () => _service.UpdateAsync(started.Id, Request(_tomorrow, 8, 12), CancellationToken.None));
        var delete = await Assert.ThrowsAsync<BusinessException>(
            () => _service.DeleteAsync(started.Id, CancellationToken.None));

        Assert.Equal("Blokada koja je već počela se ne može mijenjati.", update.Message);
        Assert.Equal("Blokada koja je već počela se ne može ukloniti.", delete.Message);
    }

    [Fact]
    public async Task Delete_OfFutureBlock_RemovesIt()
    {
        var block = await _service.InsertAsync(Request(_tomorrow, 8, 12), CancellationToken.None);

        await _service.DeleteAsync(block.Id, CancellationToken.None);

        Assert.Empty(_context.CourtBlocks);
    }

    // Posljednje nedjelje u martu sat 02:00–03:00 ne postoji.
    [Fact]
    public async Task Insert_AtTimeSkippedBySummerTime_IsRejectedOnField()
    {
        var march31 = new DateOnly(_tomorrow.Year + 1, 3, 31);
        var lastSunday = march31.AddDays(-(int)march31.DayOfWeek);
        var request = Request(lastSunday, 2, 4);
        request.StartTime = new TimeOnly(2, 30);

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _service.InsertAsync(request, CancellationToken.None));

        Assert.Equal(["Vrijeme 02:30 ne postoji tog dana zbog prelaska na ljetno vrijeme."], exception.Errors["startTime"]);
    }

    [Fact]
    public async Task List_FiltersByFacilityCourtAndPeriod_NewestFirst()
    {
        var otherFacility = await _data.FacilityAsync("Arena Centar", await _data.CityAsync("Sarajevo"), address: "Ulica 2");
        var otherCourt = await _data.CourtAsync(otherFacility, await _data.SportAsync("Košarka"));
        await _service.InsertAsync(Request(_tomorrow, 8, 10), CancellationToken.None);
        await _service.InsertAsync(Request(_tomorrow.AddDays(3), 8, 10), CancellationToken.None);
        await _service.InsertAsync(Request(_tomorrow.AddDays(10), 8, 10), CancellationToken.None);
        var other = Request(_tomorrow, 8, 10);
        other.CourtId = otherCourt.Id;
        await _service.InsertAsync(other, CancellationToken.None);

        var byFacility = await _service.GetPagedAsync(
            new CourtBlockSearchObject { SportsFacilityId = _facility.Id, DateFrom = _tomorrow, DateTo = _tomorrow.AddDays(3) },
            CancellationToken.None);
        var byCourt = await _service.GetPagedAsync(new CourtBlockSearchObject { CourtId = otherCourt.Id }, CancellationToken.None);

        Assert.Equal([_tomorrow.AddDays(3), _tomorrow], byFacility.Items.Select(item => item.Date));
        Assert.Equal("Arena Centar", Assert.Single(byCourt.Items).SportsFacilityName);
    }

    private static DateTime LocalToUtc(DateOnly date, int hour) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(new TimeOnly(hour, 0)), Sarajevo);

    private CourtBlockRequest Request(DateOnly date, int startHour, int endHour) => new()
    {
        CourtId = _court.Id,
        Date = date,
        StartTime = new TimeOnly(startHour, 0),
        EndTime = new TimeOnly(endHour, 0),
        BlockReasonId = _maintenance.Id,
    };
}
