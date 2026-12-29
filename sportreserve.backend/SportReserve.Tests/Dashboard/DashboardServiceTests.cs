using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Auth;
using SportReserve.Tests.Reservations;

namespace SportReserve.Tests.Dashboard;

public sealed class DashboardServiceTests : IAsyncLifetime
{
    private static readonly DateOnly From = new(2026, 3, 1);
    private static readonly DateOnly To = new(2026, 3, 31);

    private ReservationTestContext _test = null!;

    public async Task InitializeAsync() => _test = await ReservationTestContext.CreateAsync();

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task CountsReservationsCancellationsDaysAndSports()
    {
        var football = await AddCourtAsync("Mali fudbal");
        await AddAsync(ReservationStatusCodes.Completed, new(2026, 3, 5), 18);
        await AddAsync(ReservationStatusCodes.Cancelled, new(2026, 3, 5), 19);
        await AddAsync(ReservationStatusCodes.Completed, new(2026, 3, 7), 18, football.Id);

        var dashboard = await GetAsync();

        Assert.Equal(3, dashboard.ReservationCount);
        Assert.Equal(33.3m, dashboard.CancelledPercentage);
        Assert.Equal(31, dashboard.ReservationsByDay.Count);
        Assert.Equal(2, CountOn(dashboard, new(2026, 3, 5)));
        Assert.Equal(0, CountOn(dashboard, new(2026, 3, 6)));
        Assert.Equal(1, CountOn(dashboard, new(2026, 3, 7)));
        Assert.Equal(3, dashboard.ReservationsByDay.Sum(day => day.Count));
        Assert.Equal(
            [new SportShareResponse("Tenis", 2, 66.7m), new SportShareResponse("Mali fudbal", 1, 33.3m)],
            dashboard.ReservationsBySport);
    }

    [Fact]
    public async Task NeverConfirmedReservations_AreNotCounted()
    {
        await AddAsync(ReservationStatusCodes.Pending, new(2026, 3, 5), 18, confirmed: false);
        await AddAsync(ReservationStatusCodes.Cancelled, new(2026, 3, 5), 19, confirmed: false);
        var confirmed = await AddAsync(ReservationStatusCodes.Confirmed, new(2026, 3, 5), 20);

        var dashboard = await GetAsync();

        Assert.Equal(1, dashboard.ReservationCount);
        Assert.Equal(0m, dashboard.CancelledPercentage);
        Assert.Equal(1, Assert.Single(dashboard.ReservationsBySport).Count);
        Assert.Equal(confirmed.Id, Assert.Single(dashboard.RecentReservations).Id);
    }

    // Zimi je lokalna ponoć 23:00 UTC prethodnog dana, a poslije 29.03. (ljetno vrijeme) 22:00 UTC.
    [Fact]
    public async Task Period_FollowsLocalDaysAcrossDaylightSavingChange()
    {
        await AddAsync(ReservationStatusCodes.Completed, From.AddDays(-1), 23);
        await AddAsync(ReservationStatusCodes.Completed, From, 0);
        await AddAsync(ReservationStatusCodes.Completed, new(2026, 3, 28), 23);
        await AddAsync(ReservationStatusCodes.Completed, new(2026, 3, 30), 0);
        await AddAsync(ReservationStatusCodes.Completed, To, 23);
        await AddAsync(ReservationStatusCodes.Completed, To.AddDays(1), 0);

        var dashboard = await GetAsync();

        Assert.Equal(
            [From, new DateOnly(2026, 3, 28), new DateOnly(2026, 3, 30), To],
            dashboard.ReservationsByDay.Where(day => day.Count == 1).Select(day => day.Date));
        Assert.Equal(4, dashboard.ReservationCount);
    }

    [Fact]
    public async Task PeriodWithoutReservations_HasZeros()
    {
        var dashboard = await GetAsync();

        Assert.Equal(0, dashboard.ReservationCount);
        Assert.Equal(0m, dashboard.CancelledPercentage);
        Assert.Equal(31, dashboard.ReservationsByDay.Count);
        Assert.All(dashboard.ReservationsByDay, day => Assert.Equal(0, day.Count));
        Assert.Empty(dashboard.ReservationsBySport);
        Assert.Empty(dashboard.RecentReservations);
    }

    [Fact]
    public async Task CountsActiveFacilitiesAndCourts()
    {
        await AddCourtAsync("Mali fudbal", isActive: false);

        var dashboard = await GetAsync();

        Assert.Equal((2, 1), (dashboard.FacilityCount, dashboard.ActiveFacilityCount));
        Assert.Equal((2, 1), (dashboard.CourtCount, dashboard.ActiveCourtCount));
    }

    // Tri korisnika već postoje (jedan je deaktiviran), a administrator se ne broji.
    [Fact]
    public async Task CountsUsersWithoutAdministrator_AndNewOnlyInPeriod()
    {
        await using (var context = _test.Fresh())
        {
            var role = await context.Roles.SingleAsync(entity => entity.Name == AppRoles.User);
            foreach (var (username, date) in new[] { ("prije", From.AddDays(-1)), ("prvi", From), ("zadnji", To), ("poslije", To.AddDays(1)) })
            {
                var user = SqliteTestDatabase.NewUser(username, role);
                user.CreatedAt = ReservationTestContext.LocalToUtc(date, 12);
                context.Users.Add(user);
            }

            await context.SaveChangesAsync();
        }

        var dashboard = await GetAsync();

        Assert.Equal(7, dashboard.UserCount);
        Assert.Equal(2, dashboard.NewUserCount);
    }

    [Fact]
    public async Task RecentReservations_AreLastCreated_RegardlessOfPeriod()
    {
        var ids = new List<int>();
        for (var i = 0; i < 7; i++)
        {
            // Kasnije kreirana ima raniji termin, da se vidi da redoslijed nije po terminu.
            var reservation = await AddAsync(ReservationStatusCodes.Completed, new DateOnly(2025, 6, 20).AddDays(-i), 18);
            var createdAt = new DateTime(2025, 5, 1, 8, i, 0, DateTimeKind.Utc);
            await using var context = _test.Fresh();
            await context.Reservations.Where(entity => entity.Id == reservation.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(entity => entity.CreatedAt, createdAt));
            ids.Add(reservation.Id);
        }

        var dashboard = await GetAsync();

        Assert.Equal(0, dashboard.ReservationCount);
        Assert.Equal(ids.AsEnumerable().Reverse().Take(5), dashboard.RecentReservations.Select(reservation => reservation.Id));
    }

    [Fact]
    public async Task WithoutDates_UsesCurrentLocalMonth()
    {
        var today = ReservationTestContext.Today;

        var dashboard = await _test.DashboardService().GetAsync(new DashboardSearchObject(), CancellationToken.None);

        Assert.Equal(new DateOnly(today.Year, today.Month, 1), dashboard.DateFrom);
        Assert.Equal(new DateOnly(today.Year, today.Month, DateTime.DaysInMonth(today.Year, today.Month)), dashboard.DateTo);
    }

    private static int CountOn(DashboardResponse dashboard, DateOnly date) =>
        dashboard.ReservationsByDay.Single(day => day.Date == date).Count;

    private Task<DashboardResponse> GetAsync() =>
        _test.DashboardService().GetAsync(new DashboardSearchObject { DateFrom = From, DateTo = To }, CancellationToken.None);

    private async Task<Reservation> AddAsync(
        string statusCode, DateOnly date, int hour, int? courtId = null, bool confirmed = true)
    {
        var reservation = await _test.AddReservationAsync(
            _test.UserId, statusCode, ReservationTestContext.LocalToUtc(date, hour), confirmed);
        if (courtId.HasValue)
        {
            await using var context = _test.Fresh();
            await context.Reservations.Where(entity => entity.Id == reservation.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(entity => entity.CourtId, courtId.Value));
        }

        return reservation;
    }

    // Novi objekat s jednim terenom drugog sporta; podloga i tip su isti kao kod postojećeg terena.
    private async Task<Court> AddCourtAsync(string sportName, bool isActive = true)
    {
        await using var context = _test.Fresh();
        var existing = await context.Courts.Include(court => court.SportsFacility).SingleAsync(court => court.Id == _test.Court.Id);
        var added = new Court
        {
            Name = "Teren 2",
            Capacity = 10,
            SlotDurationMinutes = 60,
            Price = 50m,
            IsActive = isActive,
            Sport = new Sport { Name = sportName },
            SurfaceTypeId = existing.SurfaceTypeId,
            CourtTypeId = existing.CourtTypeId,
            SportsFacility = new SportsFacility
            {
                Name = "Arena Centar",
                Address = "Ulica 2",
                Phone = "036 000 000",
                WorkingHours = "08-22",
                CityId = existing.SportsFacility.CityId,
                IsActive = isActive,
            },
        };
        context.Courts.Add(added);
        await context.SaveChangesAsync();
        return added;
    }
}
