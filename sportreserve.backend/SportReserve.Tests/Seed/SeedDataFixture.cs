using SportReserve.Services.Database;
using SportReserve.Services.Seed;

namespace SportReserve.Tests.Seed;

// Hashiranje lozinki traje, pa se svaki skup podataka napravi jednom (paralelno) i dijeli među testovima.
public class SeedDataFixture
{
    public static readonly TimeZoneInfo TimeZone = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    private static readonly (string Name, DateTime NowUtc, int HoldMinutes)[] Moments =
    [
        ("običan dan", new DateTime(2026, 7, 15, 13, 20, 0, DateTimeKind.Utc), 10),
        ("običan dan, drugi put", new DateTime(2026, 7, 15, 13, 20, 0, DateTimeKind.Utc), 10),
        ("Nova godina iza ponoći", new DateTime(2026, 12, 31, 23, 30, 0, DateTimeKind.Utc), 10),
        ("poslije prelaska na ljetno vrijeme", new DateTime(2027, 3, 29, 8, 0, 0, DateTimeKind.Utc), 10),
        ("poslije prelaska na zimsko vrijeme", new DateTime(2026, 10, 26, 8, 0, 0, DateTimeKind.Utc), 10),
        ("najduži rok potvrde", new DateTime(2026, 9, 5, 17, 45, 0, DateTimeKind.Utc), 60),
    ];

    private readonly Dictionary<string, SeedSnapshot> _snapshots = Moments
        .AsParallel()
        .Select(moment => (moment.Name, Snapshot: new SeedSnapshot(
            moment.NowUtc, moment.HoldMinutes, SeedData.Create(moment.NowUtc, TimeZone, moment.HoldMinutes).Entities)))
        .ToDictionary(item => item.Name, item => item.Snapshot);

    public SeedSnapshot Regular => _snapshots[Moments[0].Name];
    public SeedSnapshot RegularAgain => _snapshots[Moments[1].Name];

    public static TheoryData<string> MomentNames => [.. Moments.Where((_, index) => index != 1).Select(moment => moment.Name)];

    public SeedSnapshot At(string moment) => _snapshots[moment];
}

public sealed record SeedSnapshot(DateTime NowUtc, int HoldMinutes, IReadOnlyList<BaseEntity> Entities)
{
    public List<T> Get<T>()
        where T : BaseEntity => Entities.OfType<T>().ToList();
}
