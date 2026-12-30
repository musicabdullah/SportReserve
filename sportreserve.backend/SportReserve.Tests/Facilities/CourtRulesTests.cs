using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Facilities;

public sealed class CourtRulesTests : IAsyncLifetime
{
    private readonly IMapper _mapper = new Mapper(MappingConfig.Create());
    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;
    private FacilityTestData _data = null!;
    private CourtService _service = null!;
    private SportsFacility _facility = null!;
    private Sport _tenis = null!;
    private SurfaceType _surfaceType = null!;
    private CourtType _courtType = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        _data = new FacilityTestData(_context);
        _service = new CourtService(_context, _mapper);
        _facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        _tenis = await _data.SportAsync("Tenis");
        _surfaceType = await _data.SurfaceTypeAsync("Šljaka");
        _courtType = await _data.CourtTypeAsync("Otvoreni");
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
    }

    [Fact]
    public async Task Insert_ReturnsNamesOfFacilityAndReferences()
    {
        var court = await _service.InsertAsync(Insert(), CancellationToken.None);

        Assert.Equal("SC Neretva", court.SportsFacilityName);
        Assert.Equal("Tenis", court.SportName);
        Assert.Equal("Šljaka", court.SurfaceTypeName);
        Assert.Equal("Otvoreni", court.CourtTypeName);
    }

    [Fact]
    public async Task Insert_WithInactiveReferencesAndMissingFacility_ListsEveryField()
    {
        var inactiveSport = await _data.SportAsync("Kriket", isActive: false);
        var inactiveSurface = await _data.SurfaceTypeAsync("Beton", isActive: false);
        var request = Insert();
        request.SportsFacilityId = 999;
        request.SportId = inactiveSport.Id;
        request.SurfaceTypeId = inactiveSurface.Id;

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _service.InsertAsync(request, CancellationToken.None));

        Assert.Equal(["sportId", "sportsFacilityId", "surfaceTypeId"], exception.Errors.Keys.Order());
        Assert.Equal(["Izabrani sport ne postoji ili nije aktivan."], exception.Errors["sportId"]);
    }

    [Fact]
    public async Task Update_KeepingLaterDeactivatedSurface_Succeeds()
    {
        var court = await _service.InsertAsync(Insert(), CancellationToken.None);
        _surfaceType.IsActive = false;
        await _context.SaveChangesAsync();
        var request = Update();
        request.Name = "Centralni teren";

        var updated = await _service.UpdateAsync(court.Id, request, CancellationToken.None);

        Assert.Equal("Centralni teren", updated.Name);
        Assert.Equal(_facility.Id, updated.SportsFacilityId);
    }

    [Fact]
    public async Task Deactivate_WithUpcomingConfirmedReservation_IsRejectedWithCount()
    {
        var court = await _data.CourtAsync(_facility, _tenis);
        await _data.ReservationAsync(court, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddHours(3));
        var request = Update();
        request.IsActive = false;

        var exception = await Assert.ThrowsAsync<BusinessException>(() => _service.UpdateAsync(court.Id, request, CancellationToken.None));

        Assert.Equal(
            "Teren Teren 1 se ne može deaktivirati jer ima predstojeće potvrđene rezervacije (1). Prvo ih otkažite.",
            exception.Message);
    }

    [Fact]
    public async Task Update_LongerSlotThanScheduleInterval_IsRejectedNamingInterval()
    {
        var court = await _data.CourtAsync(_facility, _tenis);
        await AddScheduleAsync(court, DayOfWeek.Monday, 8, 22);
        await AddScheduleAsync(court, DayOfWeek.Sunday, 9, 10);
        var request = Update();
        request.SlotDurationMinutes = 90;

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _service.UpdateAsync(court.Id, request, CancellationToken.None));

        Assert.Equal(
            ["Raspored ima interval kraći od 90 minuta (nedjelja 09:00–10:00). Prvo izmijenite raspored."],
            exception.Errors["slotDurationMinutes"]);
    }

    [Theory]
    [InlineData(90, 11)]
    [InlineData(30, 10)]
    public async Task Update_SlotThatFitsScheduleInterval_Succeeds(int slotDuration, int intervalEndHour)
    {
        var court = await _data.CourtAsync(_facility, _tenis);
        await AddScheduleAsync(court, DayOfWeek.Sunday, 9, intervalEndHour);
        var request = Update();
        request.SlotDurationMinutes = slotDuration;

        var updated = await _service.UpdateAsync(court.Id, request, CancellationToken.None);

        Assert.Equal(slotDuration, updated.SlotDurationMinutes);
    }

    [Fact]
    public async Task Delete_CourtWithReservationOrBlock_IsRejected()
    {
        var court = await _data.CourtAsync(_facility, _tenis);
        await _data.ReservationAsync(court, ReservationStatusCodes.Cancelled, DateTime.UtcNow.AddDays(-3));
        _context.CourtBlocks.Add(new CourtBlock
        {
            Court = court, BlockReason = new BlockReason { Name = "Održavanje" },
            Date = DateOnly.FromDateTime(DateTime.UtcNow.AddDays(1)), StartTime = new TimeOnly(10, 0), EndTime = new TimeOnly(12, 0),
        });
        await _context.SaveChangesAsync();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => _service.DeleteAsync(court.Id, CancellationToken.None));

        Assert.Equal(
            "Teren Teren 1 se ne može obrisati jer ga koriste: rezervacije (1), blokade (1). Umjesto brisanja ga deaktivirajte.",
            exception.Message);
    }

    [Fact]
    public async Task Delete_UnusedCourt_RemovesItsSchedule()
    {
        var court = await _data.CourtAsync(_facility, _tenis);
        _context.CourtSchedules.Add(new CourtSchedule
        {
            Court = court, DayOfWeek = DayOfWeek.Monday, StartTime = new TimeOnly(8, 0), EndTime = new TimeOnly(22, 0),
        });
        await _context.SaveChangesAsync();

        await _service.DeleteAsync(court.Id, CancellationToken.None);

        Assert.False(await _context.Courts.AnyAsync());
        Assert.False(await _context.CourtSchedules.AnyAsync());
    }

    [Fact]
    public async Task GetPaged_FiltersByFacilitySportAndStatus()
    {
        var other = await _data.FacilityAsync("Arena", await _data.CityAsync("Tuzla"));
        var fudbal = await _data.SportAsync("Fudbal");
        await _data.CourtAsync(_facility, _tenis, name: "Tenis 1");
        await _data.CourtAsync(_facility, fudbal, name: "Fudbal 1", isActive: false);
        await _data.CourtAsync(other, _tenis, name: "Arena tenis");

        var ofFacility = await _service.GetPagedAsync(new CourtSearchObject { SportsFacilityId = _facility.Id }, CancellationToken.None);
        var tenis = await _service.GetPagedAsync(new CourtSearchObject { SportId = _tenis.Id }, CancellationToken.None);
        var inactive = await _service.GetPagedAsync(new CourtSearchObject { IsActive = false }, CancellationToken.None);

        Assert.Equal(["Fudbal 1", "Tenis 1"], ofFacility.Items.Select(court => court.Name));
        Assert.Equal(["Arena tenis", "Tenis 1"], tenis.Items.Select(court => court.Name));
        Assert.Equal(["Fudbal 1"], inactive.Items.Select(court => court.Name));
    }

    private async Task AddScheduleAsync(Court court, DayOfWeek day, int startHour, int endHour)
    {
        _context.CourtSchedules.Add(new CourtSchedule
        {
            CourtId = court.Id, DayOfWeek = day, StartTime = new TimeOnly(startHour, 0), EndTime = new TimeOnly(endHour, 0),
        });
        await _context.SaveChangesAsync();
    }

    private CourtInsertRequest Insert() => new()
    {
        Name = "Teren 1", SportsFacilityId = _facility.Id, SportId = _tenis.Id, SurfaceTypeId = _surfaceType.Id,
        CourtTypeId = _courtType.Id, Capacity = 4, SlotDurationMinutes = 60, Price = 20m,
    };

    private CourtUpdateRequest Update() => new()
    {
        Name = "Teren 1", SportId = _tenis.Id, SurfaceTypeId = _surfaceType.Id, CourtTypeId = _courtType.Id,
        Capacity = 4, SlotDurationMinutes = 60, Price = 20m,
    };
}
