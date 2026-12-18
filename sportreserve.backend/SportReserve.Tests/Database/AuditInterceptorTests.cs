using Microsoft.EntityFrameworkCore;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Tests.Database;

public class AuditInterceptorTests
{
    private static readonly DateTime PastDate = new(2026, 6, 1, 12, 0, 0, DateTimeKind.Utc);

    [Fact]
    public async Task SaveChanges_NewEntity_SetsCreatedAtInUtc()
    {
        await using var context = TestDbContextFactory.Create();
        var city = new City { Name = "Mostar", PostalCode = "88000" };
        context.Add(city);

        var before = DateTime.UtcNow;
        await context.SaveChangesAsync();

        Assert.InRange(city.CreatedAt, before, DateTime.UtcNow);
        Assert.Equal(DateTimeKind.Utc, city.CreatedAt.Kind);
        Assert.Null(city.ModifiedAt);
    }

    [Fact]
    public async Task SaveChanges_NewEntityWithCreatedAt_KeepsIt()
    {
        await using var context = TestDbContextFactory.Create();
        var city = new City { Name = "Mostar", PostalCode = "88000", CreatedAt = PastDate };
        context.Add(city);

        await context.SaveChangesAsync();

        Assert.Equal(PastDate, city.CreatedAt);
    }

    [Fact]
    public async Task SaveChanges_ModifiedEntity_SetsModifiedAtAndDoesNotUpdateCreatedAt()
    {
        await using var context = TestDbContextFactory.Create();
        var city = new City { Id = 1, Name = "Mostar", PostalCode = "88000", CreatedAt = PastDate };
        var entry = context.Update(city);

        var before = DateTime.UtcNow;
        await context.SaveChangesAsync();

        Assert.NotNull(city.ModifiedAt);
        Assert.InRange(city.ModifiedAt.Value, before, DateTime.UtcNow);
        Assert.Equal(EntityState.Modified, entry.State);
        Assert.False(entry.Property(entity => entity.CreatedAt).IsModified);
    }
}
