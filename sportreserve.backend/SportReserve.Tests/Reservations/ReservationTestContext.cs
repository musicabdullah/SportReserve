using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Services.Availability;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;
using SportReserve.Tests.Facilities;

namespace SportReserve.Tests.Reservations;

// Baza s jednim objektom i terenom koji radi svaki dan 08–22 (termini od 60 min), sistemskim statusima, dodatnim
// statusom i razlozima otkazivanja. Servisi rade nad jednim kontekstom, a provjere čitaju svježim kontekstom.
internal sealed class ReservationTestContext : IAsyncDisposable
{
    public static readonly TimeZoneInfo Sarajevo = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    private static readonly IOptions<ReservationOptions> Options =
        Microsoft.Extensions.Options.Options.Create(new ReservationOptions { HoldMinutes = 10, TimeZone = "Europe/Sarajevo" });

    private readonly MemoryCache _cache = new(new MemoryCacheOptions());
    private int _number;

    private ReservationTestContext(SqliteTestDatabase database, SportReserveDbContext context)
    {
        Database = database;
        Context = context;
    }

    public SqliteTestDatabase Database { get; }
    public SportReserveDbContext Context { get; }
    public TestCurrentUser CurrentUser { get; } = new();
    public FakeMessagePublisher Publisher { get; } = new();

    public int AdminId { get; private set; }
    public int UserId { get; private set; }
    public int OtherUserId { get; private set; }
    public Court Court { get; private set; } = null!;
    public Sport Sport { get; private set; } = null!;
    public CancellationReason Reason { get; private set; } = null!;
    public CancellationReason InactiveReason { get; private set; } = null!;
    public ReservationStatus NoShow { get; private set; } = null!;
    public Dictionary<string, ReservationStatus> Statuses { get; } = [];

    public static DateOnly Today => DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Sarajevo));

    public static int CurrentYear => TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Sarajevo).Year;

    public static async Task<ReservationTestContext> CreateAsync(params IInterceptor[] interceptors)
    {
        var database = await SqliteTestDatabase.CreateAsync();
        var test = new ReservationTestContext(database, database.CreateContext(interceptors));
        await test.SeedAsync();
        return test;
    }

    public static DateTime LocalToUtc(DateOnly date, int hour) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(new TimeOnly(hour, 0)), Sarajevo);

    public ReservationService ReservationService() =>
        new(Context, new AvailabilityService(Context, Options), CurrentUser, Publisher, Options, NullLogger<ReservationService>.Instance);

    public AdminReservationService AdminService() =>
        new(Context, CurrentUser, Publisher, Options, NullLogger<AdminReservationService>.Instance);

    public UserService UserService() => new(Context, CurrentUser, Options, NullLogger<UserService>.Instance);

    public AdminUserService AdminUserService() =>
        new(
            Context,
            CurrentUser,
            new TokenSessionService(Context, _cache, CurrentUser, NullLogger<TokenSessionService>.Instance),
            Publisher,
            NullLogger<AdminUserService>.Instance);

    public DashboardService DashboardService() => new(Context, Options);

    public ReportService ReportService() => new(Context, Options);

    public ReservationLifecycleService LifecycleService() => new(Context);

    public AvailabilityService AvailabilityService() => new(Context, Options);

    public SportReserveDbContext Fresh() => Database.CreateContext();

    // Rezervacija u bilo kom stanju, mimo pravila; za provjeru čitanja i rokova.
    public async Task<Reservation> AddReservationAsync(
        int userId, string statusCode, DateTime startUtc, bool confirmed = true, DateTime? holdExpiresUtc = null, decimal price = 50m)
    {
        var status = Statuses[statusCode];
        await using var context = Fresh();
        var reservation = new Reservation
        {
            ReservationNumber = $"T-{++_number:00000}",
            UserId = userId,
            CourtId = Court.Id,
            StartUtc = startUtc,
            EndUtc = startUtc.AddHours(1),
            Price = price,
            HoldExpiresUtc = holdExpiresUtc ?? startUtc,
            ConfirmedAt = confirmed ? startUtc.AddDays(-3) : null,
            HoldsSlot = statusCode is ReservationStatusCodes.Pending or ReservationStatusCodes.Confirmed,
            ReservationStatusId = status.Id,
        };
        context.Reservations.Add(reservation);
        await context.SaveChangesAsync();
        return reservation;
    }

    public async ValueTask DisposeAsync()
    {
        _cache.Dispose();
        await Context.DisposeAsync();
        await Database.DisposeAsync();
    }

    private async Task SeedAsync()
    {
        var data = new FacilityTestData(Context);
        Sport = await data.SportAsync("Tenis");
        var facility = await data.FacilityAsync("SC Neretva", await data.CityAsync("Mostar"));
        Court = await data.CourtAsync(facility, Sport);
        foreach (var day in Enum.GetValues<DayOfWeek>())
        {
            Context.CourtSchedules.Add(new CourtSchedule
            {
                CourtId = Court.Id, DayOfWeek = day, StartTime = new TimeOnly(8, 0), EndTime = new TimeOnly(22, 0),
            });
        }

        foreach (var code in new[]
        {
            ReservationStatusCodes.Pending, ReservationStatusCodes.Confirmed, ReservationStatusCodes.Completed, ReservationStatusCodes.Cancelled,
        })
        {
            Statuses[code] = new ReservationStatus
            {
                Name = code,
                Code = code,
                Color = "#475569",
                CountsTowardsValue = code is ReservationStatusCodes.Confirmed or ReservationStatusCodes.Completed,
                IsSystem = true,
            };
            Context.ReservationStatuses.Add(Statuses[code]);
        }

        NoShow = new ReservationStatus { Name = "Nije se pojavio", Color = "#B91C1C" };
        Reason = new CancellationReason { Name = "Kvar na terenu" };
        InactiveReason = new CancellationReason { Name = "Stari razlog", IsActive = false };
        var userRole = await Context.Roles.SingleAsync(role => role.Name == AppRoles.User);
        var other = SqliteTestDatabase.NewUser("drugi", userRole);
        Context.AddRange(NoShow, Reason, InactiveReason, other);
        await Context.SaveChangesAsync();

        AdminId = await Context.Users.Where(user => user.Username == "desktop").Select(user => user.Id).SingleAsync();
        UserId = await Context.Users.Where(user => user.Username == "mobile").Select(user => user.Id).SingleAsync();
        OtherUserId = other.Id;
        CurrentUser.UserId = UserId;
        Context.ChangeTracker.Clear();
    }

    public sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }

        public Guid TokenId => Guid.Empty;

        public DateTime TokenExpiresUtc => DateTime.MaxValue;
    }
}
