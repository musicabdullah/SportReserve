using MapsterMapper;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Facilities;

public sealed class CourtScheduleRulesTests : IAsyncLifetime
{
    private readonly IMapper _mapper = new Mapper(MappingConfig.Create());
    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;
    private CourtScheduleService _service = null!;
    private Court _court = null!;
    private Court _otherCourt = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        var data = new FacilityTestData(_context);
        _service = new CourtScheduleService(_context, _mapper);
        var facility = await data.FacilityAsync("SC Neretva", await data.CityAsync("Mostar"));
        var sport = await data.SportAsync("Tenis");
        _court = await data.CourtAsync(facility, sport);
        _otherCourt = await data.CourtAsync(facility, sport, name: "Teren 2");
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
    }

    [Fact]
    public async Task Insert_WhereOneEndsWhenOtherStarts_IsAllowed()
    {
        await _service.InsertAsync(Request(DayOfWeek.Monday, 8, 12), CancellationToken.None);

        var second = await _service.InsertAsync(Request(DayOfWeek.Monday, 12, 16), CancellationToken.None);

        Assert.Equal(new TimeOnly(12, 0), second.StartTime);
        Assert.Equal(DayOfWeek.Monday, second.DayOfWeek);
    }

    [Theory]
    [InlineData(11, 14)]
    [InlineData(6, 9)]
    [InlineData(9, 10)]
    [InlineData(7, 13)]
    public async Task Insert_OverlappingSameCourtAndDay_IsRejectedNamingExistingInterval(int startHour, int endHour)
    {
        await _service.InsertAsync(Request(DayOfWeek.Monday, 8, 12), CancellationToken.None);

        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => _service.InsertAsync(Request(DayOfWeek.Monday, startHour, endHour), CancellationToken.None));

        Assert.Equal(["Interval se preklapa s postojećim intervalom 08:00–12:00 (ponedjeljak)."], exception.Errors["startTime"]);
    }

    [Fact]
    public async Task Insert_SameHoursOnOtherDayOrCourt_IsAllowed()
    {
        await _service.InsertAsync(Request(DayOfWeek.Monday, 8, 12), CancellationToken.None);

        await _service.InsertAsync(Request(DayOfWeek.Tuesday, 8, 12), CancellationToken.None);
        var request = Request(DayOfWeek.Monday, 8, 12);
        request.CourtId = _otherCourt.Id;
        await _service.InsertAsync(request, CancellationToken.None);

        Assert.Equal(3, _context.CourtSchedules.Count());
    }

    [Fact]
    public async Task Insert_ShorterThanOneSlot_IsRejected_AndExactlyOneSlotIsAllowed()
    {
        var tooShort = Request(DayOfWeek.Friday, 8, 8);
        tooShort.EndTime = new TimeOnly(8, 30);

        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => _service.InsertAsync(tooShort, CancellationToken.None));
        await _service.InsertAsync(Request(DayOfWeek.Friday, 8, 9), CancellationToken.None);

        Assert.Equal(["Interval mora trajati bar 60 minuta, koliko traje jedan termin ovog terena."], exception.Errors["endTime"]);
    }

    [Fact]
    public async Task Update_DoesNotCollideWithItself()
    {
        var schedule = await _service.InsertAsync(Request(DayOfWeek.Sunday, 8, 12), CancellationToken.None);

        var updated = await _service.UpdateAsync(schedule.Id, Request(DayOfWeek.Sunday, 8, 13), CancellationToken.None);

        Assert.Equal(new TimeOnly(13, 0), updated.EndTime);
    }

    [Fact]
    public async Task Update_IntoAnotherInterval_IsRejected()
    {
        await _service.InsertAsync(Request(DayOfWeek.Sunday, 8, 12), CancellationToken.None);
        var later = await _service.InsertAsync(Request(DayOfWeek.Sunday, 14, 18), CancellationToken.None);

        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => _service.UpdateAsync(later.Id, Request(DayOfWeek.Sunday, 11, 18), CancellationToken.None));

        Assert.Equal(["Interval se preklapa s postojećim intervalom 08:00–12:00 (nedjelja)."], exception.Errors["startTime"]);
    }

    [Fact]
    public async Task Insert_ForMissingCourt_IsRejectedOnCourtField()
    {
        var request = Request(DayOfWeek.Monday, 8, 12);
        request.CourtId = 999;

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _service.InsertAsync(request, CancellationToken.None));

        Assert.Equal(["Izabrani teren ne postoji."], exception.Errors["courtId"]);
    }

    [Fact]
    public async Task List_IsFilteredByCourt_AndOrderedFromMondayToSunday()
    {
        await _service.InsertAsync(Request(DayOfWeek.Sunday, 8, 12), CancellationToken.None);
        await _service.InsertAsync(Request(DayOfWeek.Monday, 16, 20), CancellationToken.None);
        await _service.InsertAsync(Request(DayOfWeek.Monday, 8, 12), CancellationToken.None);
        var other = Request(DayOfWeek.Monday, 8, 12);
        other.CourtId = _otherCourt.Id;
        await _service.InsertAsync(other, CancellationToken.None);

        var page = await _service.GetPagedAsync(new CourtScheduleSearchObject { CourtId = _court.Id }, CancellationToken.None);

        Assert.Equal(
            [(DayOfWeek.Monday, 8), (DayOfWeek.Monday, 16), (DayOfWeek.Sunday, 8)],
            page.Items.Select(item => (item.DayOfWeek, item.StartTime.Hour)));
    }

    [Fact]
    public async Task Delete_RemovesInterval()
    {
        var schedule = await _service.InsertAsync(Request(DayOfWeek.Monday, 8, 12), CancellationToken.None);

        await _service.DeleteAsync(schedule.Id, CancellationToken.None);

        Assert.Empty(_context.CourtSchedules);
    }

    private CourtScheduleRequest Request(DayOfWeek day, int startHour, int endHour) => new()
    {
        CourtId = _court.Id,
        DayOfWeek = day,
        StartTime = new TimeOnly(startHour, 0),
        EndTime = new TimeOnly(endHour, 0),
    };
}
