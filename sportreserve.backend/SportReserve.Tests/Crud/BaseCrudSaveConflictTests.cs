using Mapster;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Caching.Memory;
using SportReserve.Model.Exceptions;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Crud;

// Drugi zahtjev upiše svoju izmjenu između provjere i snimanja, pa je zadnja odbrana indeks ili FK u bazi.
public sealed class BaseCrudSaveConflictTests : IAsyncLifetime
{
    private readonly MemoryCache _memoryCache = new(new MemoryCacheOptions());
    private SqliteTestDatabase _database = null!;

    public async Task InitializeAsync() => _database = await SqliteTestDatabase.CreateAsync();

    public async Task DisposeAsync()
    {
        await _database.DisposeAsync();
        _memoryCache.Dispose();
    }

    [Fact]
    public async Task Insert_NameTakenMeanwhile_IsConflict()
    {
        await using var context = CreateContext(other => AddCityAsync(other, "Mostar"));

        await AssertConflictAsync(() => Service(context).InsertAsync(Request("Mostar"), CancellationToken.None));
    }

    [Fact]
    public async Task Update_NameTakenMeanwhile_IsConflict()
    {
        var id = await AddCityAsync("Tuzla");
        await using var context = CreateContext(other => AddCityAsync(other, "Mostar"));

        await AssertConflictAsync(() => Service(context).UpdateAsync(id, Request("Mostar"), CancellationToken.None));
    }

    [Fact]
    public async Task Delete_UsedMeanwhile_IsConflict()
    {
        var id = await AddCityAsync("Tuzla");
        await using var context = CreateContext(other => other.Users.ExecuteUpdateAsync(
            setters => setters.SetProperty(user => user.CityId, id)));

        await AssertConflictAsync(() => Service(context).DeleteAsync(id, CancellationToken.None));
    }

    [Fact]
    public async Task Delete_DeletedMeanwhile_IsConflict()
    {
        var id = await AddCityAsync("Tuzla");
        await using var context = CreateContext(other => other.Cities.Where(city => city.Id == id).ExecuteDeleteAsync());

        await AssertConflictAsync(() => Service(context).DeleteAsync(id, CancellationToken.None));
    }

    [Fact]
    public async Task OtherDatabaseError_IsNotHidden()
    {
        await using var context = CreateContext(_ => throw new DbUpdateException("Baza nije dostupna."));

        await Assert.ThrowsAsync<DbUpdateException>(
            () => Service(context).InsertAsync(Request("Mostar"), CancellationToken.None));
    }

    private static async Task AssertConflictAsync(Func<Task> save)
    {
        var exception = await Assert.ThrowsAsync<ConflictException>(save);
        Assert.Equal("Podaci su u međuvremenu promijenjeni. Osvježite listu i pokušajte ponovo.", exception.Message);
    }

    private static TestCityRequest Request(string name) => new() { Name = name, PostalCode = "75000" };

    private TestCityService Service(SportReserveDbContext context) =>
        new(context, new Mapper(new TypeAdapterConfig()), new ReferenceDataCache(_memoryCache));

    private async Task<int> AddCityAsync(string name)
    {
        await using var context = _database.CreateContext();
        return await AddCityAsync(context, name);
    }

    private static async Task<int> AddCityAsync(SportReserveDbContext context, string name)
    {
        var city = new City { Name = name, PostalCode = "88000" };
        context.Cities.Add(city);
        await context.SaveChangesAsync();
        return city.Id;
    }

    private SportReserveDbContext CreateContext(Func<SportReserveDbContext, Task> beforeSave) =>
        _database.CreateContext(new BeforeSaveInterceptor(async () =>
        {
            await using var other = _database.CreateContext();
            await beforeSave(other);
        }));

    private sealed class BeforeSaveInterceptor(Func<Task> action) : SaveChangesInterceptor
    {
        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default)
        {
            await action();
            return result;
        }
    }
}
