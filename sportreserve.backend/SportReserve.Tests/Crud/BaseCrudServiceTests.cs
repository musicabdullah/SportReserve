using Mapster;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Crud;

public sealed class BaseCrudServiceTests : IAsyncLifetime
{
    private readonly MemoryCache _memoryCache = new(new MemoryCacheOptions());
    private readonly IMapper _mapper = new Mapper(new TypeAdapterConfig());
    private ReferenceDataCache _cache = null!;
    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;
    private TestCityService _service = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        _cache = new ReferenceDataCache(_memoryCache);
        _service = new TestCityService(_context, _mapper, _cache);
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
        _memoryCache.Dispose();
    }

    [Theory]
    [InlineData(500, PagingRules.MaxPageSize)]
    [InlineData(0, 1)]
    [InlineData(-5, 1)]
    [InlineData(30, 30)]
    public void PageSize_IsLimited(int requested, int expected) =>
        Assert.Equal(expected, new BaseSearchObject { PageSize = requested }.PageSize);

    [Theory]
    [InlineData(0, 1)]
    [InlineData(int.MaxValue, PagingRules.MaxPage)]
    public void Page_IsLimited(int requested, int expected) =>
        Assert.Equal(expected, new BaseSearchObject { Page = requested }.Page);

    [Fact]
    public async Task GetPaged_HugePage_ReturnsEmptyPage()
    {
        await AddCitiesAsync(3);

        var result = await _service.GetPagedAsync(
            new ReferenceSearchObject { Page = int.MaxValue, PageSize = PagingRules.MaxPageSize }, CancellationToken.None);

        Assert.Empty(result.Items);
        Assert.Equal(3, result.TotalCount);
    }

    [Fact]
    public async Task GetPaged_PageSizeOverMax_ReturnsAtMostMax()
    {
        await AddCitiesAsync(PagingRules.MaxPageSize + 5);

        var result = await _service.GetPagedAsync(new ReferenceSearchObject { PageSize = 500 }, CancellationToken.None);

        Assert.Equal(PagingRules.MaxPageSize, result.PageSize);
        Assert.Equal(PagingRules.MaxPageSize, result.Items.Count);
        Assert.Equal(PagingRules.MaxPageSize + 5, result.TotalCount);
    }

    [Fact]
    public async Task GetPaged_ReturnsRequestedPageSortedByName()
    {
        await AddCitiesAsync(25);

        var result = await _service.GetPagedAsync(new ReferenceSearchObject { Page = 2, PageSize = 10 }, CancellationToken.None);

        Assert.Equal(25, result.TotalCount);
        Assert.Equal(2, result.Page);
        Assert.Equal(Enumerable.Range(11, 10).Select(CityName), result.Items.Select(city => city.Name));
    }

    [Fact]
    public async Task GetPaged_FiltersByNameAndActive()
    {
        await AddCitiesAsync(3);
        await _service.InsertAsync(new TestCityRequest { Name = "Mostar", PostalCode = "88000", IsActive = false }, CancellationToken.None);

        var byName = await _service.GetPagedAsync(new ReferenceSearchObject { Fts = " ost " }, CancellationToken.None);
        var inactive = await _service.GetPagedAsync(new ReferenceSearchObject { IsActive = false }, CancellationToken.None);
        var active = await _service.GetPagedAsync(new ReferenceSearchObject { IsActive = true }, CancellationToken.None);

        Assert.Equal(["Mostar"], byName.Items.Select(city => city.Name));
        Assert.Equal(["Mostar"], inactive.Items.Select(city => city.Name));
        Assert.Equal(3, active.TotalCount);
    }

    [Fact]
    public async Task GetPaged_FirstPageWithoutFilters_IsCachedUntilChangeThroughService()
    {
        var city = await _service.InsertAsync(NewRequest("Tuzla"), CancellationToken.None);
        await _service.GetPagedAsync(new ReferenceSearchObject(), CancellationToken.None);

        await RenameDirectlyAsync(city.Id, "Promijenjeno mimo servisa");
        Assert.Equal(["Tuzla"], await FirstPageNamesAsync());

        await _service.UpdateAsync(city.Id, NewRequest("Tuzla grad"), CancellationToken.None);
        Assert.Equal(["Tuzla grad"], await FirstPageNamesAsync());

        await _service.InsertAsync(NewRequest("Zenica"), CancellationToken.None);
        Assert.Equal(["Tuzla grad", "Zenica"], await FirstPageNamesAsync());

        await _service.DeleteAsync(city.Id, CancellationToken.None);
        Assert.Equal(["Zenica"], await FirstPageNamesAsync());
    }

    [Fact]
    public async Task GetPaged_WithFts_IsNotCached()
    {
        var city = await _service.InsertAsync(NewRequest("Tuzla"), CancellationToken.None);
        var byName = new ReferenceSearchObject { Fts = "Tuz" };
        await _service.GetPagedAsync(byName, CancellationToken.None);

        await RenameDirectlyAsync(city.Id, "Tuzla nova");

        Assert.Equal("Tuzla nova", (await _service.GetPagedAsync(byName, CancellationToken.None)).Items.Single().Name);
    }

    [Fact]
    public async Task GetPaged_ActiveFirstPage_IsCachedSeparatelyUntilChange()
    {
        var city = await _service.InsertAsync(NewRequest("Tuzla"), CancellationToken.None);
        var active = new ReferenceSearchObject { IsActive = true };
        var inactive = new ReferenceSearchObject { IsActive = false };
        await _service.GetPagedAsync(active, CancellationToken.None);
        await _service.GetPagedAsync(inactive, CancellationToken.None);

        await RenameDirectlyAsync(city.Id, "Promijenjeno mimo servisa");
        Assert.Equal("Tuzla", (await _service.GetPagedAsync(active, CancellationToken.None)).Items.Single().Name);
        Assert.Empty((await _service.GetPagedAsync(inactive, CancellationToken.None)).Items);

        await _service.UpdateAsync(city.Id, new TestCityRequest { Name = "Tuzla grad", PostalCode = "75000", IsActive = false }, CancellationToken.None);

        Assert.Empty((await _service.GetPagedAsync(active, CancellationToken.None)).Items);
        Assert.Equal("Tuzla grad", (await _service.GetPagedAsync(inactive, CancellationToken.None)).Items.Single().Name);
    }

    [Fact]
    public async Task GetPaged_OutsideReferenceService_IsNotCached()
    {
        var city = await _service.InsertAsync(NewRequest("Tuzla"), CancellationToken.None);
        var service = new PlainCityService(_context, _mapper);
        await service.GetPagedAsync(new BaseSearchObject(), CancellationToken.None);

        await RenameDirectlyAsync(city.Id, "Tuzla nova");

        Assert.Equal("Tuzla nova", (await service.GetPagedAsync(new BaseSearchObject(), CancellationToken.None)).Items.Single().Name);
    }

    [Fact]
    public async Task GetPaged_TwoModelsOfSameEntity_KeepSeparateCacheEntries()
    {
        // Sa zajedničkim ključem bi drugi servis dobio PagedResult prvog i pao na InvalidCastException.
        var city = await _service.InsertAsync(NewRequest("Tuzla"), CancellationToken.None);
        var nameService = new CityNameService(_context, _mapper, _cache);
        await _service.GetPagedAsync(new ReferenceSearchObject(), CancellationToken.None);
        await nameService.GetPagedAsync(new ReferenceSearchObject(), CancellationToken.None);

        await RenameDirectlyAsync(city.Id, "Promijenjeno mimo servisa");

        Assert.Equal(["Tuzla"], await FirstPageNamesAsync());
        Assert.Equal("Tuzla", (await nameService.GetPagedAsync(new ReferenceSearchObject(), CancellationToken.None)).Items.Single().Name);
    }

    [Fact]
    public async Task GetById_ReturnsModel()
    {
        var city = await _service.InsertAsync(NewRequest("Bihać"), CancellationToken.None);

        Assert.Equal(city, await _service.GetByIdAsync(city.Id, CancellationToken.None));
    }

    [Fact]
    public async Task MissingId_ThrowsNotFound()
    {
        Assert.Equal("Grad ne postoji.",
            (await Assert.ThrowsAsync<NotFoundException>(() => _service.GetByIdAsync(999, CancellationToken.None))).Message);
        await Assert.ThrowsAsync<NotFoundException>(() => _service.UpdateAsync(999, NewRequest("X"), CancellationToken.None));
        await Assert.ThrowsAsync<NotFoundException>(() => _service.DeleteAsync(999, CancellationToken.None));
    }

    [Fact]
    public async Task Delete_UsedCity_IsRefusedWithUsage()
    {
        var city = await _service.InsertAsync(NewRequest("Mostar"), CancellationToken.None);
        var user = await _context.Users.FirstAsync();
        user.CityId = city.Id;
        await _context.SaveChangesAsync();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => _service.DeleteAsync(city.Id, CancellationToken.None));

        Assert.Equal("Grad Mostar se ne može obrisati jer ga koriste: korisnici (1). Umjesto brisanja ga deaktivirajte.", exception.Message);
        Assert.True(await _context.Cities.AnyAsync(entity => entity.Id == city.Id));
    }

    private static TestCityRequest NewRequest(string name) => new() { Name = name, PostalCode = "75000" };

    private static string CityName(int number) => $"Grad {number:D3}";

    private async Task AddCitiesAsync(int count)
    {
        _context.Cities.AddRange(Enumerable.Range(1, count).Select(number => new City { Name = CityName(number), PostalCode = "71000" }));
        await _context.SaveChangesAsync();
    }

    private async Task RenameDirectlyAsync(int id, string name)
    {
        await using var other = _database.CreateContext();
        await other.Cities.Where(city => city.Id == id).ExecuteUpdateAsync(setters => setters.SetProperty(city => city.Name, name));
    }

    private async Task<string[]> FirstPageNamesAsync() =>
        (await _service.GetPagedAsync(new ReferenceSearchObject(), CancellationToken.None)).Items.Select(city => city.Name).ToArray();

    public record CityNameResponse(int Id, string Name);

    // Servis van šifarnika (kao budući servis objekata): lista ide uvijek u bazu.
    private sealed class PlainCityService(SportReserveDbContext context, IMapper mapper)
        : BaseCRUDService<TestCityResponse, BaseSearchObject, City, TestCityRequest, TestCityRequest>(context, mapper)
    {
        protected override string NotFoundMessage => "Grad ne postoji.";
    }

    // Drugi DTO nad istim entitetom i istim kešom.
    private sealed class CityNameService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
        : BaseReferenceService<CityNameResponse, ReferenceSearchObject, City, TestCityRequest, TestCityRequest>(context, mapper, cache)
    {
        protected override string NotFoundMessage => "Grad ne postoji.";

        protected override string Label => "Grad";
    }
}
