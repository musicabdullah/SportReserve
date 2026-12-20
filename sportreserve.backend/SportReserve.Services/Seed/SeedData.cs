using SportReserve.Services.Database;

namespace SportReserve.Services.Seed;

// Svi podaci za testiranje, napravljeni u memoriji. Za isti trenutak nastaju isti podaci,
// osim onoga što mora biti slučajno (salt, identifikatori tokena i poruka).
public sealed class SeedData
{
    private const int RandomSeed = 230183;
    private const int SystemStartedDaysAgo = 215;

    private SeedData(IReadOnlyList<BaseEntity> entities) => Entities = entities;

    public IReadOnlyList<BaseEntity> Entities { get; }

    public static SeedData Create(DateTime nowUtc, TimeZoneInfo timeZone, int holdMinutes)
    {
        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(nowUtc, timeZone));

        var reference = new ReferenceSeed();
        var users = new UserSeed(nowUtc, reference);
        var facilities = new FacilitySeed(nowUtc, today, reference);
        var reservations = new ReservationSeed(
            nowUtc, timeZone, holdMinutes, today, reference, users, facilities, new Random(RandomSeed));

        List<BaseEntity> entities = [.. reference.All, .. users.All, .. facilities.All, .. reservations.All];

        // Šifarnici, objekti, tereni i rasporedi postoje od početka rada sistema.
        foreach (var entity in entities.Where(entity => entity.CreatedAt == default))
        {
            entity.CreatedAt = nowUtc.AddDays(-SystemStartedDaysAgo);
        }

        return new SeedData(entities);
    }
}
