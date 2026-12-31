using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using static SportReserve.Tests.Reservations.ReservationTestContext;

namespace SportReserve.Tests.Reservations;

public sealed class ReservationServiceTests : IAsyncLifetime
{
    private static readonly DateOnly Tomorrow = Today.AddDays(1);

    private ReservationTestContext _test = null!;
    private ReservationService _service = null!;

    public async Task InitializeAsync()
    {
        _test = await CreateAsync();
        _service = _test.ReservationService();
    }

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task Hold_CreatesPendingWithCopiedPriceDeadlineAndHistory()
    {
        var before = DateTime.UtcNow;

        var hold = await HoldAsync(Tomorrow, 10);

        Assert.Equal(ReservationStatusCodes.Pending, hold.StatusCode);
        Assert.Equal(LocalToUtc(Tomorrow, 10), hold.StartUtc);
        Assert.Equal(LocalToUtc(Tomorrow, 11), hold.EndUtc);
        Assert.Equal(50m, hold.Price);
        Assert.InRange(hold.HoldExpiresUtc, before.AddMinutes(10), DateTime.UtcNow.AddMinutes(10));
        Assert.Null(hold.ConfirmedAt);
        Assert.Equal(_test.UserId, hold.UserId);
        var history = Assert.Single(hold.History);
        Assert.Null(history.OldStatusName);
        Assert.Equal(StatusChangeActor.User, history.Actor);

        await using var context = _test.Fresh();
        Assert.True((await context.Reservations.SingleAsync()).HoldsSlot);
        Assert.Empty(_test.Publisher.Messages);
    }

    // Isto pravilo koje koristi HoldAsync; termin koji počinje za par minuta se u testu ne može zadati kroz raspored.
    [Theory]
    [InlineData(5, 5)]
    [InlineData(10, 10)]
    [InlineData(60, 10)]
    public void HoldDeadline_IsNeverAfterStart(int minutesToStart, int expectedMinutes)
    {
        var now = new DateTime(2026, 12, 23, 12, 0, 0, DateTimeKind.Utc);

        Assert.Equal(now.AddMinutes(expectedMinutes), ReservationService.GetHoldDeadline(now, now.AddMinutes(minutesToStart), holdMinutes: 10));
    }

    [Fact]
    public async Task Confirm_StartedSlot_IsConflictAndStaysPending()
    {
        var started = await _test.AddReservationAsync(
            _test.UserId, ReservationStatusCodes.Pending, DateTime.UtcNow.AddMinutes(-4), confirmed: false,
            holdExpiresUtc: DateTime.UtcNow.AddMinutes(1));

        var exception = await Assert.ThrowsAsync<ConflictException>(
            () => _service.ConfirmAsync(started.Id, new ReservationConfirmRequest(), CancellationToken.None));

        Assert.Equal("Termin je već počeo. Izaberite drugi termin.", exception.Message);
        Assert.Empty(_test.Publisher.Messages);
        await using var context = _test.Fresh();
        Assert.Null((await context.Reservations.SingleAsync()).ConfirmedAt);
    }

    [Fact]
    public async Task Details_HideAdministratorNameFromUserButNotFromAdministrator()
    {
        var hold = await HoldAsync(Tomorrow, 10);
        await _service.ConfirmAsync(hold.Id, new ReservationConfirmRequest(), CancellationToken.None);
        _test.CurrentUser.UserId = _test.AdminId;
        await _test.AdminService().CancelAsync(
            hold.Id, new AdminReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None);
        var forAdmin = await _test.AdminService().GetByIdAsync(hold.Id, CancellationToken.None);
        _test.CurrentUser.UserId = _test.UserId;

        var forUser = await _service.GetByIdAsync(hold.Id, CancellationToken.None);

        Assert.Equal(["Test Korisnik", "Test Korisnik", "Test Korisnik"], forAdmin.History.Select(entry => entry.ChangedByName));
        Assert.Equal(["Test Korisnik", "Test Korisnik", null], forUser.History.Select(entry => entry.ChangedByName));
        Assert.Equal(StatusChangeActor.Admin, forUser.History[2].Actor);
        Assert.Equal("Kvar na terenu", forUser.History[2].Reason);
    }

    [Fact]
    public async Task Hold_NumberContinuesAfterLargestOfCurrentYear()
    {
        var existing = await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Completed, DateTime.UtcNow.AddDays(-5));
        await using (var context = _test.Fresh())
        {
            await context.Reservations.Where(reservation => reservation.Id == existing.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(reservation => reservation.ReservationNumber, $"R-{CurrentYear}-00041"));
        }

        var hold = await HoldAsync(Tomorrow, 10);

        Assert.Equal($"R-{CurrentYear}-00042", hold.ReservationNumber);
    }

    [Fact]
    public async Task Hold_FirstOfYear_GetsNumberOne()
    {
        var hold = await HoldAsync(Tomorrow, 10);

        Assert.Equal($"R-{CurrentYear}-00001", hold.ReservationNumber);
    }

    [Fact]
    public async Task SecondHold_CancelsPreviousPendingAndReleasesItsSlot()
    {
        var first = await HoldAsync(Tomorrow, 10);

        var second = await HoldAsync(Tomorrow, 12);

        await using var context = _test.Fresh();
        var cancelled = await context.Reservations.Include(reservation => reservation.StatusHistory)
            .SingleAsync(reservation => reservation.Id == first.Id);
        Assert.Equal(_test.Statuses[ReservationStatusCodes.Cancelled].Id, cancelled.ReservationStatusId);
        Assert.False(cancelled.HoldsSlot);
        var entry = cancelled.StatusHistory.OrderBy(history => history.Id).Last();
        Assert.Equal(StatusChangeActor.System, entry.Actor);
        Assert.Null(entry.ChangedByUserId);
        Assert.Equal(ReservationNotes.ReplacedByAnotherSlot, entry.Note);
        Assert.Equal(ReservationStatusCodes.Pending, second.StatusCode);

        // Termin prve rezervacije je opet slobodan za drugog korisnika.
        _test.CurrentUser.UserId = _test.OtherUserId;
        Assert.Equal(ReservationStatusCodes.Pending, (await HoldAsync(Tomorrow, 10)).StatusCode);
    }

    [Fact]
    public async Task Hold_SameSlotAgain_ReplacesOwnPending()
    {
        var first = await HoldAsync(Tomorrow, 10);

        var again = await HoldAsync(Tomorrow, 10);

        Assert.NotEqual(first.Id, again.Id);
        await using var context = _test.Fresh();
        Assert.Equal(1, await context.Reservations.CountAsync(reservation => reservation.HoldsSlot));
    }

    [Fact]
    public async Task Hold_FourthUpcoming_IsRejected()
    {
        for (var day = 2; day <= 4; day++)
        {
            await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(day), 10));
        }

        var exception = await Assert.ThrowsAsync<BusinessException>(() => HoldAsync(Tomorrow, 10));

        Assert.StartsWith("Možete imati najviše 3 predstojeće rezervacije.", exception.Message);
        await using var context = _test.Fresh();
        Assert.Equal(3, await context.Reservations.CountAsync());
    }

    [Fact]
    public async Task Hold_OwnPendingDoesNotCountTowardsLimit()
    {
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(2), 10));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(3), 10));
        await HoldAsync(Today.AddDays(4), 10);

        var replaced = await HoldAsync(Today.AddDays(5), 10);

        Assert.Equal(ReservationStatusCodes.Pending, replaced.StatusCode);
    }

    [Fact]
    public async Task Hold_PastAndCancelledReservationsDoNotCountTowardsLimit()
    {
        for (var day = 1; day <= 3; day++)
        {
            await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, LocalToUtc(Today.AddDays(-day), 10));
            await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, LocalToUtc(Today.AddDays(day + 1), 10));
        }

        Assert.Equal(ReservationStatusCodes.Pending, (await HoldAsync(Tomorrow, 10)).StatusCode);
    }

    [Fact]
    public async Task Hold_BookedSlot_IsConflict()
    {
        await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Confirmed, LocalToUtc(Tomorrow, 10));

        var exception = await Assert.ThrowsAsync<ConflictException>(() => HoldAsync(Tomorrow, 10));

        Assert.Equal(ReservationService.SlotTakenMessage, exception.Message);
    }

    [Fact]
    public async Task Hold_BlockedSlot_IsConflict()
    {
        await using (var context = _test.Fresh())
        {
            context.CourtBlocks.Add(new CourtBlock
            {
                CourtId = _test.Court.Id, Date = Tomorrow, StartTime = new TimeOnly(9, 0), EndTime = new TimeOnly(12, 0),
                BlockReason = new BlockReason { Name = "Održavanje" },
            });
            await context.SaveChangesAsync();
        }

        await Assert.ThrowsAsync<ConflictException>(() => HoldAsync(Tomorrow, 10));
    }

    [Fact]
    public async Task Hold_StartNotOnSlotBoundary_IsConflict() =>
        await Assert.ThrowsAsync<ConflictException>(() => _service.HoldAsync(
            new ReservationHoldRequest { CourtId = _test.Court.Id, StartUtc = LocalToUtc(Tomorrow, 10).AddMinutes(15) },
            CancellationToken.None));

    [Fact]
    public async Task Hold_InactiveCourt_IsConflict()
    {
        await using (var context = _test.Fresh())
        {
            await context.Courts.ExecuteUpdateAsync(setters => setters.SetProperty(court => court.IsActive, false));
        }

        await Assert.ThrowsAsync<ConflictException>(() => HoldAsync(Tomorrow, 10));
    }

    [Fact]
    public async Task Hold_InactiveCity_IsConflict()
    {
        await DeactivateCityAsync();

        await Assert.ThrowsAsync<ConflictException>(() => HoldAsync(Tomorrow, 10));
    }

    [Fact]
    public async Task Hold_MoreThanThirtyDaysAhead_IsValidationError()
    {
        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => HoldAsync(Today.AddDays(ReservationRules.MaxDaysAhead + 1), 10));

        Assert.True(exception.Errors.ContainsKey("date"));
    }

    [Fact]
    public async Task Hold_UnknownCourt_IsNotFound() =>
        await Assert.ThrowsAsync<NotFoundException>(() => _service.HoldAsync(
            new ReservationHoldRequest { CourtId = 999, StartUtc = LocalToUtc(Tomorrow, 10) }, CancellationToken.None));

    // Utrka koju provjera ne vidi: drugi zahtjev upiše isti termin između provjere i upisa. Unique indeks nad
    // HoldsSlot odbija drugi upis, a servis to vraća kao 409.
    [Fact]
    public async Task Hold_SlotTakenBetweenCheckAndInsert_IsConflictFromUniqueIndex()
    {
        var race = new CompetingInsertInterceptor(_ => (LocalToUtc(Tomorrow, 10), "R-RACE-00001", true));
        await using var test = await CreateAsync(race);

        var exception = await Assert.ThrowsAsync<ConflictException>(() => test.ReservationService().HoldAsync(
            new ReservationHoldRequest { CourtId = test.Court.Id, StartUtc = LocalToUtc(Tomorrow, 10) }, CancellationToken.None));

        Assert.Equal(ReservationService.SlotTakenMessage, exception.Message);
        Assert.Equal(1, race.Inserted);
    }

    [Fact]
    public async Task Hold_NumberTakenByConcurrentRequest_RetriesWithNewNumber()
    {
        var race = new CompetingInsertInterceptor(reservation => (LocalToUtc(Tomorrow, 15), reservation.ReservationNumber, false));
        await using var test = await CreateAsync(race);

        var hold = await test.ReservationService().HoldAsync(
            new ReservationHoldRequest { CourtId = test.Court.Id, StartUtc = LocalToUtc(Tomorrow, 10) }, CancellationToken.None);

        Assert.Equal(ReservationStatusCodes.Pending, hold.StatusCode);
        Assert.Equal(1, race.Inserted);
        Assert.Equal(2, race.Attempts);
    }

    [Fact]
    public async Task Hold_NumberTakenOnEveryAttempt_IsConflictAfterThreeAttempts()
    {
        var race = new CompetingInsertInterceptor(
            reservation => (LocalToUtc(Tomorrow, 15), reservation.ReservationNumber, false), everyAttempt: true);
        await using var test = await CreateAsync(race);

        var exception = await Assert.ThrowsAsync<ConflictException>(() => test.ReservationService().HoldAsync(
            new ReservationHoldRequest { CourtId = test.Court.Id, StartUtc = LocalToUtc(Tomorrow, 10) }, CancellationToken.None));

        Assert.Equal(ReservationService.RetryMessage, exception.Message);
        Assert.Equal(3, race.Attempts);
        await using var context = test.Fresh();
        Assert.Empty(await context.Reservations.ToListAsync());
    }

    [Fact]
    public async Task UniqueIndex_RejectsSecondActiveReservationForSameSlot()
    {
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Pending, LocalToUtc(Tomorrow, 10), confirmed: false);

        await Assert.ThrowsAsync<DbUpdateException>(
            () => _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Confirmed, LocalToUtc(Tomorrow, 10)));

        // Otkazana rezervacija ne drži termin, pa se termin može ponovo rezervisati.
        await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Cancelled, LocalToUtc(Tomorrow, 11));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Tomorrow, 11));
    }

    [Fact]
    public async Task Confirm_BeforeDeadline_ConfirmsSavesNoteAndPublishesEmail()
    {
        var hold = await HoldAsync(Tomorrow, 10);

        var confirmed = await _service.ConfirmAsync(hold.Id, new ReservationConfirmRequest { Note = "  Donosim lopte " }, CancellationToken.None);

        Assert.Equal(ReservationStatusCodes.Confirmed, confirmed.StatusCode);
        Assert.NotNull(confirmed.ConfirmedAt);
        Assert.Equal("Donosim lopte", confirmed.Note);
        Assert.Equal(2, confirmed.History.Count);
        var message = Assert.Single(_test.Publisher.Messages);
        Assert.Equal(EmailType.ReservationConfirmed, message.Type);
        Assert.Equal(_test.UserId, message.UserId);
        Assert.Equal(hold.Id, message.ReservationId);
    }

    [Fact]
    public async Task Confirm_AfterDeadline_IsConflict()
    {
        var expired = await _test.AddReservationAsync(
            _test.UserId, ReservationStatusCodes.Pending, LocalToUtc(Tomorrow, 10), confirmed: false,
            holdExpiresUtc: DateTime.UtcNow.AddSeconds(-1));

        var exception = await Assert.ThrowsAsync<ConflictException>(
            () => _service.ConfirmAsync(expired.Id, new ReservationConfirmRequest(), CancellationToken.None));

        Assert.Equal("Vrijeme za potvrdu je isteklo.", exception.Message);
        Assert.Empty(_test.Publisher.Messages);
    }

    [Fact]
    public async Task Confirm_CourtDeactivatedWhilePending_IsConflict()
    {
        var hold = await HoldAsync(Tomorrow, 10);
        await using (var context = _test.Fresh())
        {
            await context.Courts.ExecuteUpdateAsync(setters => setters.SetProperty(court => court.IsActive, false));
        }

        await Assert.ThrowsAsync<ConflictException>(
            () => _service.ConfirmAsync(hold.Id, new ReservationConfirmRequest(), CancellationToken.None));
    }

    [Fact]
    public async Task Confirm_CityDeactivatedWhilePending_IsConflict()
    {
        var hold = await HoldAsync(Tomorrow, 10);
        await DeactivateCityAsync();

        await Assert.ThrowsAsync<ConflictException>(
            () => _service.ConfirmAsync(hold.Id, new ReservationConfirmRequest(), CancellationToken.None));
    }

    private async Task DeactivateCityAsync()
    {
        await using var context = _test.Fresh();
        await context.Cities.ExecuteUpdateAsync(setters => setters.SetProperty(city => city.IsActive, false));
    }

    [Fact]
    public async Task Confirm_AlreadyConfirmed_IsRejected()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Tomorrow, 10));

        await Assert.ThrowsAsync<BusinessException>(
            () => _service.ConfirmAsync(reservation.Id, new ReservationConfirmRequest(), CancellationToken.None));
    }

    [Fact]
    public async Task OtherUsersReservation_IsNotFoundForEveryAction()
    {
        var foreign = await _test.AddReservationAsync(
            _test.OtherUserId, ReservationStatusCodes.Pending, LocalToUtc(Tomorrow, 10), confirmed: false,
            holdExpiresUtc: DateTime.UtcNow.AddMinutes(5));

        await Assert.ThrowsAsync<NotFoundException>(() => _service.GetByIdAsync(foreign.Id, CancellationToken.None));
        await Assert.ThrowsAsync<NotFoundException>(
            () => _service.ConfirmAsync(foreign.Id, new ReservationConfirmRequest(), CancellationToken.None));
        await Assert.ThrowsAsync<NotFoundException>(
            () => _service.CancelAsync(foreign.Id, new ReservationCancelRequest(), CancellationToken.None));

        await using var context = _test.Fresh();
        Assert.Equal(_test.Statuses[ReservationStatusCodes.Pending].Id, (await context.Reservations.SingleAsync()).ReservationStatusId);
    }

    [Fact]
    public async Task CancelPending_ReleasesSlotWithoutEmail()
    {
        var hold = await HoldAsync(Tomorrow, 10);

        var cancelled = await _service.CancelAsync(hold.Id, new ReservationCancelRequest(), CancellationToken.None);

        Assert.Equal(ReservationStatusCodes.Cancelled, cancelled.StatusCode);
        Assert.Empty(_test.Publisher.Messages);
        await using var context = _test.Fresh();
        Assert.False((await context.Reservations.SingleAsync()).HoldsSlot);
    }

    [Fact]
    public async Task CancelConfirmed_BeforeDeadline_SavesReasonAndPublishesEmail()
    {
        var reservation = await _test.AddReservationAsync(
            _test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddHours(3));

        var cancelled = await _service.CancelAsync(
            reservation.Id, new ReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None);

        Assert.Equal(ReservationStatusCodes.Cancelled, cancelled.StatusCode);
        Assert.Equal("Kvar na terenu", cancelled.History.Last().Reason);
        var message = Assert.Single(_test.Publisher.Messages);
        Assert.Equal(EmailType.ReservationCancelled, message.Type);
    }

    [Fact]
    public async Task CancelConfirmed_OneHourFiftyNineMinutesBefore_IsRejected()
    {
        var reservation = await _test.AddReservationAsync(
            _test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddHours(1).AddMinutes(59));

        await Assert.ThrowsAsync<BusinessException>(
            () => _service.CancelAsync(reservation.Id, new ReservationCancelRequest(), CancellationToken.None));

        Assert.Empty(_test.Publisher.Messages);
        await using var context = _test.Fresh();
        Assert.True((await context.Reservations.SingleAsync()).HoldsSlot);
    }

    [Fact]
    public async Task Cancel_WithInactiveReason_IsValidationError()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(1));

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _service.CancelAsync(
            reservation.Id, new ReservationCancelRequest { CancellationReasonId = _test.InactiveReason.Id }, CancellationToken.None));

        Assert.True(exception.Errors.ContainsKey("cancellationReasonId"));
    }

    [Fact]
    public async Task Cancel_CompletedReservation_IsRejected()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, DateTime.UtcNow.AddDays(-1));

        await Assert.ThrowsAsync<BusinessException>(
            () => _service.CancelAsync(reservation.Id, new ReservationCancelRequest(), CancellationToken.None));
    }

    [Fact]
    public async Task Price_StaysAsCopiedAfterCourtPriceChange()
    {
        var hold = await HoldAsync(Tomorrow, 10);
        await using (var context = _test.Fresh())
        {
            await context.Courts.ExecuteUpdateAsync(setters => setters.SetProperty(court => court.Price, 80m));
        }

        var confirmed = await _service.ConfirmAsync(hold.Id, new ReservationConfirmRequest(), CancellationToken.None);

        Assert.Equal(50m, confirmed.Price);
        Assert.Equal(80m, (await HoldAsync(Tomorrow, 12)).Price);
    }

    [Fact]
    public async Task MyList_HasOnlyConfirmedOwnReservationsPerTab()
    {
        var upcoming = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(2), 10));
        var later = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(3), 10));
        var completed = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, LocalToUtc(Today.AddDays(-2), 10));
        var cancelled = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, LocalToUtc(Today.AddDays(4), 10));
        var noShow = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, LocalToUtc(Today.AddDays(-3), 10));
        await using (var context = _test.Fresh())
        {
            await context.Reservations.Where(reservation => reservation.Id == noShow.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(reservation => reservation.ReservationStatusId, _test.NoShow.Id));
        }

        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Pending, LocalToUtc(Today.AddDays(5), 10), confirmed: false);
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, LocalToUtc(Today.AddDays(6), 10), confirmed: false);
        await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(2), 11));

        Assert.Equal([upcoming.Id, later.Id], await MyIdsAsync(MyReservationTab.Upcoming));
        Assert.Equal([completed.Id, noShow.Id], await MyIdsAsync(MyReservationTab.Completed));
        Assert.Equal([cancelled.Id], await MyIdsAsync(MyReservationTab.Cancelled));
        Assert.Equal([upcoming.Id, later.Id, cancelled.Id, completed.Id, noShow.Id], await MyIdsAsync(MyReservationTab.All));
    }

    [Fact]
    public async Task MyList_StartedReservationIsNotUpcomingAndPagesDoNotOverlap()
    {
        var started = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(-1), 10));
        var completed = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, LocalToUtc(Today.AddDays(-2), 10));
        var later = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(3), 10));
        var upcoming = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(2), 10));

        var first = await _service.GetPagedAsync(new MyReservationSearchObject { PageSize = 3 }, CancellationToken.None);
        var second = await _service.GetPagedAsync(new MyReservationSearchObject { Page = 2, PageSize = 3 }, CancellationToken.None);

        Assert.Equal([upcoming.Id, later.Id, started.Id], first.Items.Select(item => item.Id));
        Assert.Equal([completed.Id], second.Items.Select(item => item.Id));
    }

    [Fact]
    public async Task MyList_FiltersByLocalMonthAndSport()
    {
        var thisMonth = new DateOnly(Today.Year, Today.Month, 1);
        var inMonth = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, LocalToUtc(thisMonth, 10));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, LocalToUtc(thisMonth.AddDays(-1), 10));

        var page = await _service.GetPagedAsync(
            new MyReservationSearchObject { Year = thisMonth.Year, Month = thisMonth.Month, SportId = _test.Sport.Id }, CancellationToken.None);
        var otherSport = await _service.GetPagedAsync(new MyReservationSearchObject { SportId = 999 }, CancellationToken.None);

        Assert.Equal([inMonth.Id], page.Items.Select(item => item.Id));
        Assert.Empty(otherSport.Items);
    }

    [Fact]
    public async Task MyDetail_IncludesOwnPendingWithoutNotifications()
    {
        var hold = await HoldAsync(Tomorrow, 10);

        var details = await _service.GetByIdAsync(hold.Id, CancellationToken.None);

        Assert.Equal(ReservationStatusCodes.Pending, details.StatusCode);
        Assert.Equal("SC Neretva", details.SportsFacilityName);
        Assert.Equal("Mostar", details.CityName);
        Assert.Equal(details.StartUtc.AddHours(-ReservationRules.CancellationDeadlineHours), details.CancellationDeadlineUtc);
        Assert.Empty(details.Notifications);
    }

    private Task<ReservationDetailsResponse> HoldAsync(DateOnly date, int hour) =>
        _service.HoldAsync(new ReservationHoldRequest { CourtId = _test.Court.Id, StartUtc = LocalToUtc(date, hour) }, CancellationToken.None);

    private async Task<int[]> MyIdsAsync(MyReservationTab tab) =>
        (await _service.GetPagedAsync(new MyReservationSearchObject { Tab = tab }, CancellationToken.None))
            .Items.Select(item => item.Id).ToArray();

    // Prije prvog upisa nove rezervacije ubaci drugu rezervaciju u istoj transakciji, kao da je istovremeni zahtjev
    // stigao između provjere i upisa.
    private sealed class CompetingInsertInterceptor(
        Func<Reservation, (DateTime StartUtc, string Number, bool HoldsSlot)> competitor, bool everyAttempt = false)
        : SaveChangesInterceptor
    {
        public int Inserted { get; private set; }
        public int Attempts { get; private set; }

        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default)
        {
            var added = eventData.Context!.ChangeTracker.Entries<Reservation>()
                .Where(entry => entry.State == EntityState.Added)
                .Select(entry => entry.Entity)
                .FirstOrDefault();
            if (added is null)
            {
                return result;
            }

            Attempts++;
            if (Inserted == 0 || everyAttempt)
            {
                Inserted++;
                var (startUtc, number, holdsSlot) = competitor(added);
                await eventData.Context.Database.ExecuteSqlInterpolatedAsync($"""
                    INSERT INTO Reservations (ReservationNumber, StartUtc, EndUtc, Price, HoldExpiresUtc, HoldsSlot,
                        UserId, CourtId, ReservationStatusId, CreatedAt)
                    VALUES ({number}, {startUtc}, {startUtc.AddHours(1)}, 50, {startUtc}, {holdsSlot},
                        {added.UserId}, {added.CourtId}, {added.ReservationStatusId}, {DateTime.UtcNow})
                    """, cancellationToken);
            }

            return result;
        }
    }
}
