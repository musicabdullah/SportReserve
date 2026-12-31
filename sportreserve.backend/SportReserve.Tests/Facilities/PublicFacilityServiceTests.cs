using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Facilities;

public sealed class PublicFacilityServiceTests : IAsyncLifetime
{
    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;
    private FacilityTestData _data = null!;
    private PublicFacilityService _service = null!;
    private int _userId;
    private City _mostar = null!;
    private Sport _tenis = null!;
    private Sport _fudbal = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        _data = new FacilityTestData(_context);
        _userId = await _context.Users.Where(user => user.Username == "mobile").Select(user => user.Id).SingleAsync();
        _service = new PublicFacilityService(_context, new TestCurrentUser(_userId));
        _mostar = await _data.CityAsync("Mostar");
        _tenis = await _data.SportAsync("Tenis");
        _fudbal = await _data.SportAsync("Fudbal");
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
    }

    [Fact]
    public async Task HiddenFacilities_AreNotListed_AndDetailsAreNotFound()
    {
        var visible = await _data.FacilityAsync("Vidljiv", _mostar);
        await _data.CourtAsync(visible, _tenis);
        var inactive = await _data.FacilityAsync("Neaktivan", _mostar, isActive: false);
        await _data.CourtAsync(inactive, _tenis);
        var inInactiveCity = await _data.FacilityAsync("U neaktivnom gradu", await _data.CityAsync("Tuzla", isActive: false));
        await _data.CourtAsync(inInactiveCity, _tenis);
        var withoutActiveCourt = await _data.FacilityAsync("Bez aktivnog terena", _mostar);
        await _data.CourtAsync(withoutActiveCourt, _tenis, isActive: false);

        var page = await _service.GetPagedAsync(new PublicFacilitySearchObject(), CancellationToken.None);

        Assert.Equal(["Vidljiv"], page.Items.Select(item => item.Name));
        foreach (var hidden in new[] { inactive, inInactiveCity, withoutActiveCourt })
        {
            await Assert.ThrowsAsync<NotFoundException>(() => _service.GetDetailsAsync(hidden.Id, CancellationToken.None));
        }

        Assert.False(await _context.FacilityViews.AnyAsync());
    }

    [Fact]
    public async Task SportAndMaxPrice_MustMatchTheSameCourt()
    {
        var mixed = await _data.FacilityAsync("Jeftin fudbal, skup tenis", _mostar);
        await _data.CourtAsync(mixed, _fudbal, price: 10m, name: "Fudbal");
        await _data.CourtAsync(mixed, _tenis, price: 40m, name: "Tenis");
        var cheapTenis = await _data.FacilityAsync("Jeftin tenis", _mostar);
        await _data.CourtAsync(cheapTenis, _tenis, price: 15m);

        var page = await _service.GetPagedAsync(
            new PublicFacilitySearchObject { SportId = _tenis.Id, MaxPrice = 20m }, CancellationToken.None);

        Assert.Equal(["Jeftin tenis"], page.Items.Select(item => item.Name));
    }

    [Fact]
    public async Task MaxPrice_ExcludesMoreExpensive_AndMinPriceIgnoresInactiveCourts()
    {
        var cheap = await _data.FacilityAsync("Jeftin", _mostar);
        await _data.CourtAsync(cheap, _tenis, price: 15m, name: "Tenis 1");
        await _data.CourtAsync(cheap, _tenis, price: 25m, name: "Tenis 2");
        await _data.CourtAsync(cheap, _fudbal, price: 5m, isActive: false, name: "Zatvoren");
        var expensive = await _data.FacilityAsync("Skup", _mostar);
        await _data.CourtAsync(expensive, _tenis, price: 60m);

        var page = await _service.GetPagedAsync(new PublicFacilitySearchObject { MaxPrice = 20m }, CancellationToken.None);

        var item = Assert.Single(page.Items);
        Assert.Equal("Jeftin", item.Name);
        Assert.Equal(15m, item.MinPrice);
        Assert.Equal(2, item.CourtCount);
        Assert.Equal(["Tenis"], item.Sports);
    }

    [Fact]
    public async Task SortByPrice_UsesLowestPrice_ThenName()
    {
        foreach (var (name, price) in new[] { ("C", 30m), ("A", 30m), ("B", 10m) })
        {
            await _data.CourtAsync(await _data.FacilityAsync(name, _mostar), _tenis, price: price);
        }

        var byPrice = await _service.GetPagedAsync(
            new PublicFacilitySearchObject { SortBy = FacilitySortBy.Price }, CancellationToken.None);
        var byName = await _service.GetPagedAsync(new PublicFacilitySearchObject(), CancellationToken.None);

        Assert.Equal(["B", "A", "C"], byPrice.Items.Select(item => item.Name));
        Assert.Equal(["A", "B", "C"], byName.Items.Select(item => item.Name));
    }

    [Fact]
    public async Task Details_ReturnOnlyActiveCourts_AndRecordOneViewPer30Minutes()
    {
        var facility = await _data.FacilityAsync("SC Neretva", _mostar);
        await _data.CourtAsync(facility, _tenis, name: "Tenis");
        await _data.CourtAsync(facility, _fudbal, isActive: false, name: "Fudbal");

        var details = await _service.GetDetailsAsync(facility.Id, CancellationToken.None);
        await _service.GetDetailsAsync(facility.Id, CancellationToken.None);

        Assert.Equal(["Tenis"], details.Courts.Select(court => court.Name));
        var view = await _context.FacilityViews.SingleAsync();
        Assert.Equal(_userId, view.UserId);
        Assert.Equal(facility.Id, view.SportsFacilityId);

        await _context.Database.ExecuteSqlInterpolatedAsync(
            $"UPDATE FacilityViews SET CreatedAt = {DateTime.UtcNow.AddMinutes(-31)} WHERE Id = {view.Id}");
        await _service.GetDetailsAsync(facility.Id, CancellationToken.None);

        Assert.Equal(2, await _context.FacilityViews.CountAsync());
    }

    private sealed record TestCurrentUser(int UserId) : ICurrentUserService
    {
        public Guid TokenId => Guid.Empty;

        public DateTime TokenExpiresUtc => DateTime.MaxValue;
    }
}
