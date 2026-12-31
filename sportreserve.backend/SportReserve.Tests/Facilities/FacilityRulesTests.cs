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

public sealed class FacilityRulesTests : IAsyncLifetime
{
    private readonly IMapper _mapper = new Mapper(MappingConfig.Create());
    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;
    private FacilityTestData _data = null!;
    private FacilityService _service = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        _data = new FacilityTestData(_context);
        _service = new FacilityService(_context, _mapper);
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
    }

    [Fact]
    public async Task Insert_WithActiveCity_ReturnsCityNameAndNoCourts()
    {
        var city = await _data.CityAsync("Mostar");

        var facility = await _service.InsertAsync(Request(city.Id), CancellationToken.None);

        Assert.Equal("Mostar", facility.CityName);
        Assert.Empty(facility.Sports);
        Assert.Equal(0, facility.CourtCount);
    }

    [Fact]
    public async Task Insert_WithInactiveOrMissingCity_IsValidationErrorOnCityId()
    {
        var inactive = await _data.CityAsync("Mostar", isActive: false);

        var forInactive = await Assert.ThrowsAsync<ValidationException>(
            () => _service.InsertAsync(Request(inactive.Id), CancellationToken.None));
        var forMissing = await Assert.ThrowsAsync<ValidationException>(
            () => _service.InsertAsync(Request(999), CancellationToken.None));

        Assert.Equal(["Izabrani grad ne postoji ili nije aktivan."], forInactive.Errors["cityId"]);
        Assert.True(forMissing.Errors.ContainsKey("cityId"));
    }

    [Fact]
    public async Task Update_KeepingLaterDeactivatedCity_Succeeds_ButSwitchingToInactiveCity_Fails()
    {
        var mostar = await _data.CityAsync("Mostar");
        var tuzla = await _data.CityAsync("Tuzla", isActive: false);
        var facility = await _data.FacilityAsync("SC Neretva", mostar);
        mostar.IsActive = false;
        await _context.SaveChangesAsync();

        var updated = await _service.UpdateAsync(facility.Id, Request(mostar.Id, name: "SC Neretva 2"), CancellationToken.None);
        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => _service.UpdateAsync(facility.Id, Request(tuzla.Id), CancellationToken.None));

        Assert.Equal("SC Neretva 2", updated.Name);
        Assert.True(exception.Errors.ContainsKey("cityId"));
    }

    [Fact]
    public async Task Update_ReturnsSportsAndCourtCount()
    {
        var facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        var tenis = await _data.SportAsync("Tenis");
        await _data.CourtAsync(facility, tenis, name: "Teren 1");
        await _data.CourtAsync(facility, await _data.SportAsync("Fudbal"), name: "Teren 2");
        await _data.CourtAsync(facility, tenis, name: "Teren 3");

        var updated = await _service.UpdateAsync(facility.Id, Request(facility.CityId, name: "SC Neretva"), CancellationToken.None);

        Assert.Equal(["Fudbal", "Tenis"], updated.Sports);
        Assert.Equal(3, updated.CourtCount);
    }

    [Fact]
    public async Task Delete_FacilityWithCourt_IsRejected()
    {
        var facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        await _data.CourtAsync(facility, await _data.SportAsync("Tenis"));

        var exception = await Assert.ThrowsAsync<BusinessException>(() => _service.DeleteAsync(facility.Id, CancellationToken.None));

        Assert.Equal(
            "Objekat SC Neretva se ne može obrisati jer ga koriste: tereni (1). Umjesto brisanja ga deaktivirajte.",
            exception.Message);
    }

    [Fact]
    public async Task Delete_FacilityWithoutCourts_RemovesItsViews()
    {
        var facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        _context.FacilityViews.Add(new FacilityView { UserId = (await _context.Users.FirstAsync()).Id, SportsFacilityId = facility.Id });
        await _context.SaveChangesAsync();

        await _service.DeleteAsync(facility.Id, CancellationToken.None);

        Assert.False(await _context.SportsFacilities.AnyAsync());
        Assert.False(await _context.FacilityViews.AnyAsync());
    }

    [Fact]
    public async Task Deactivate_WithUpcomingConfirmedReservations_IsRejectedWithCount()
    {
        var facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        var court = await _data.CourtAsync(facility, await _data.SportAsync("Tenis"));
        await _data.ReservationAsync(court, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(1));
        await _data.ReservationAsync(court, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(2));

        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => _service.UpdateAsync(facility.Id, Request(facility.CityId, isActive: false), CancellationToken.None));

        Assert.Equal(
            "Objekat SC Neretva se ne može deaktivirati jer ima predstojeće potvrđene rezervacije (2). Prvo ih otkažite.",
            exception.Message);
    }

    [Fact]
    public async Task Deactivate_WithOnlyPastConfirmedPendingOrCancelled_Succeeds()
    {
        var facility = await _data.FacilityAsync("SC Neretva", await _data.CityAsync("Mostar"));
        var court = await _data.CourtAsync(facility, await _data.SportAsync("Tenis"));
        await _data.ReservationAsync(court, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(-1));
        await _data.ReservationAsync(court, ReservationStatusCodes.Pending, DateTime.UtcNow.AddDays(1));
        await _data.ReservationAsync(court, ReservationStatusCodes.Cancelled, DateTime.UtcNow.AddDays(2));

        var updated = await _service.UpdateAsync(facility.Id, Request(facility.CityId, isActive: false), CancellationToken.None);

        Assert.False(updated.IsActive);
    }

    [Fact]
    public async Task GetPaged_FiltersByAddressSportCityAndStatus()
    {
        var mostar = await _data.CityAsync("Mostar");
        var tuzla = await _data.CityAsync("Tuzla");
        var tenis = await _data.SportAsync("Tenis");
        var neretva = await _data.FacilityAsync("SC Neretva", mostar, address: "Bulevar 12");
        await _data.CourtAsync(neretva, tenis);
        await _data.FacilityAsync("Arena", tuzla, address: "Mejdan bb");
        await _data.FacilityAsync("Hum", mostar, isActive: false);

        var byAddress = await _service.GetPagedAsync(new FacilitySearchObject { Fts = "Bulevar" }, CancellationToken.None);
        var bySport = await _service.GetPagedAsync(new FacilitySearchObject { SportId = tenis.Id }, CancellationToken.None);
        var byCity = await _service.GetPagedAsync(new FacilitySearchObject { CityId = tuzla.Id }, CancellationToken.None);
        var inactive = await _service.GetPagedAsync(new FacilitySearchObject { IsActive = false }, CancellationToken.None);

        Assert.Equal(["SC Neretva"], byAddress.Items.Select(item => item.Name));
        Assert.Equal(["SC Neretva"], bySport.Items.Select(item => item.Name));
        Assert.Equal(["Tenis"], bySport.Items.Single().Sports);
        Assert.Equal(["Arena"], byCity.Items.Select(item => item.Name));
        Assert.Equal(["Hum"], inactive.Items.Select(item => item.Name));
    }

    private static FacilityRequest Request(int cityId, string name = "SC Neretva", bool isActive = true) => new()
    {
        Name = name, Address = "Ulica 1", Phone = "036 000 000", WorkingHours = "08-22", CityId = cityId, IsActive = isActive,
    };
}
