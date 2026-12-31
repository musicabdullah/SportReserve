using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;
using static SportReserve.Tests.Reservations.ReservationTestContext;

namespace SportReserve.Tests.Reservations;

public sealed class ReservationLifecycleServiceTests : IAsyncLifetime
{
    private static readonly DateOnly Tomorrow = Today.AddDays(1);

    // Sat je fiksan za cijeli test, a servis ga dobija kao parametar.
    private static readonly DateTime NowUtc = new(DateTime.UtcNow.Ticks / TimeSpan.TicksPerSecond * TimeSpan.TicksPerSecond, DateTimeKind.Utc);

    private ReservationTestContext _test = null!;

    public async Task InitializeAsync() => _test = await CreateAsync();

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task ExpireHolds_ExpiredPending_IsCancelledBySystem()
    {
        var reservation = await AddPendingAsync(LocalToUtc(Tomorrow, 10), holdExpiresUtc: NowUtc.AddMinutes(-1));

        var count = await _test.LifecycleService().ExpireHoldsAsync(NowUtc, CancellationToken.None);

        Assert.Equal(1, count);
        var saved = await LoadAsync(reservation.Id);
        Assert.Equal(ReservationStatusCodes.Cancelled, saved.ReservationStatus.Code);
        Assert.False(saved.HoldsSlot);
        var entry = Assert.Single(saved.StatusHistory);
        Assert.Equal(_test.Statuses[ReservationStatusCodes.Pending].Id, entry.OldStatusId);
        Assert.Equal(_test.Statuses[ReservationStatusCodes.Cancelled].Id, entry.NewStatusId);
        Assert.Equal(StatusChangeActor.System, entry.Actor);
        Assert.Null(entry.ChangedByUserId);
        Assert.Null(entry.CancellationReasonId);
        Assert.Equal(ReservationNotes.HoldExpired, entry.Note);
        Assert.Equal(NowUtc, entry.CreatedAt);
    }

    [Fact]
    public async Task ExpireHolds_DeadlineExactlyNow_IsCancelled_OneSecondLater_StaysPending()
    {
        var atDeadline = await AddPendingAsync(LocalToUtc(Tomorrow, 10), holdExpiresUtc: NowUtc);
        var stillOpen = await AddPendingAsync(LocalToUtc(Tomorrow, 11), holdExpiresUtc: NowUtc.AddSeconds(1));

        var count = await _test.LifecycleService().ExpireHoldsAsync(NowUtc, CancellationToken.None);

        Assert.Equal(1, count);
        Assert.Equal(ReservationStatusCodes.Cancelled, (await LoadAsync(atDeadline.Id)).ReservationStatus.Code);
        Assert.Equal(ReservationStatusCodes.Pending, (await LoadAsync(stillOpen.Id)).ReservationStatus.Code);
    }

    [Fact]
    public async Task ExpireHolds_IgnoresOtherStatusesWithPastDeadline()
    {
        var past = NowUtc.AddDays(-1);
        var codes = new[] { ReservationStatusCodes.Confirmed, ReservationStatusCodes.Completed, ReservationStatusCodes.Cancelled };
        for (var i = 0; i < codes.Length; i++)
        {
            await _test.AddReservationAsync(_test.UserId, codes[i], LocalToUtc(Tomorrow, 10 + i), holdExpiresUtc: past);
        }

        var count = await _test.LifecycleService().ExpireHoldsAsync(NowUtc, CancellationToken.None);

        Assert.Equal(0, count);
        await using var context = _test.Fresh();
        Assert.Empty(await context.ReservationStatusHistory.ToListAsync());
    }

    [Fact]
    public async Task CompleteFinished_OnlyConfirmedWhoseSlotEnded()
    {
        var ended = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, NowUtc.AddHours(-2));
        var endsNow = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, NowUtc.AddHours(-1));
        var inProgress = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, NowUtc.AddMinutes(-30));
        var upcoming = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Tomorrow, 10));
        var pendingEnded = await AddPendingAsync(NowUtc.AddHours(-3), holdExpiresUtc: NowUtc.AddHours(-4));

        var count = await _test.LifecycleService().CompleteFinishedAsync(NowUtc, CancellationToken.None);

        Assert.Equal(2, count);
        foreach (var id in new[] { ended.Id, endsNow.Id })
        {
            var saved = await LoadAsync(id);
            Assert.Equal(ReservationStatusCodes.Completed, saved.ReservationStatus.Code);
            Assert.False(saved.HoldsSlot);
            var entry = Assert.Single(saved.StatusHistory);
            Assert.Equal(StatusChangeActor.System, entry.Actor);
            Assert.Null(entry.ChangedByUserId);
            Assert.Null(entry.Note);
        }

        Assert.Equal(ReservationStatusCodes.Confirmed, (await LoadAsync(inProgress.Id)).ReservationStatus.Code);
        Assert.Equal(ReservationStatusCodes.Confirmed, (await LoadAsync(upcoming.Id)).ReservationStatus.Code);
        Assert.Equal(ReservationStatusCodes.Pending, (await LoadAsync(pendingEnded.Id)).ReservationStatus.Code);
    }

    [Fact]
    public async Task SecondRun_ChangesNothingAndAddsNoHistory()
    {
        await AddPendingAsync(LocalToUtc(Tomorrow, 10), holdExpiresUtc: NowUtc.AddMinutes(-1));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, NowUtc.AddHours(-2));
        var service = _test.LifecycleService();
        await service.ExpireHoldsAsync(NowUtc, CancellationToken.None);
        await service.CompleteFinishedAsync(NowUtc, CancellationToken.None);

        var again = _test.LifecycleService();
        var expired = await again.ExpireHoldsAsync(NowUtc.AddMinutes(1), CancellationToken.None);
        var completed = await again.CompleteFinishedAsync(NowUtc.AddMinutes(1), CancellationToken.None);

        Assert.Equal(0, expired);
        Assert.Equal(0, completed);
        await using var context = _test.Fresh();
        Assert.Equal(2, await context.ReservationStatusHistory.CountAsync());
    }

    [Fact]
    public async Task ExpireHolds_ProcessesAtMostOneBatchPerCall()
    {
        for (var i = 0; i <= ReservationLifecycleService.BatchSize; i++)
        {
            await AddPendingAsync(NowUtc.AddHours(i + 1), holdExpiresUtc: NowUtc.AddMinutes(-1));
        }

        var service = _test.LifecycleService();

        Assert.Equal(ReservationLifecycleService.BatchSize, await service.ExpireHoldsAsync(NowUtc, CancellationToken.None));
        Assert.Equal(1, await service.ExpireHoldsAsync(NowUtc, CancellationToken.None));
        Assert.Equal(0, await service.ExpireHoldsAsync(NowUtc, CancellationToken.None));
    }

    [Fact]
    public async Task ExpireHolds_ReleasesSlot()
    {
        var startUtc = LocalToUtc(Tomorrow, 10);
        await AddPendingAsync(startUtc, holdExpiresUtc: DateTime.UtcNow.AddMinutes(-1));
        Assert.Equal(SlotStatus.Booked, await SlotStatusAsync(startUtc));

        await _test.LifecycleService().ExpireHoldsAsync(DateTime.UtcNow, CancellationToken.None);

        Assert.Equal(SlotStatus.Free, await SlotStatusAsync(startUtc));
    }

    [Fact]
    public async Task ExpireHolds_ReservationChangedConcurrently_ThrowsAndWritesNothing()
    {
        var first = await AddPendingAsync(LocalToUtc(Tomorrow, 10), holdExpiresUtc: NowUtc.AddMinutes(-1));
        var second = await AddPendingAsync(LocalToUtc(Tomorrow, 11), holdExpiresUtc: NowUtc.AddMinutes(-1));
        await using var context = _test.Database.CreateContext(new ConcurrentChangeInterceptor(_test.Database, second.Id));
        var service = new ReservationLifecycleService(context);

        await Assert.ThrowsAsync<DbUpdateConcurrencyException>(() => service.ExpireHoldsAsync(NowUtc, CancellationToken.None));

        Assert.Equal(ReservationStatusCodes.Pending, (await LoadAsync(first.Id)).ReservationStatus.Code);
        Assert.Equal(ReservationStatusCodes.Pending, (await LoadAsync(second.Id)).ReservationStatus.Code);
        await using var fresh = _test.Fresh();
        Assert.Empty(await fresh.ReservationStatusHistory.ToListAsync());
    }

    private Task<Reservation> AddPendingAsync(DateTime startUtc, DateTime holdExpiresUtc) =>
        _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Pending, startUtc, confirmed: false, holdExpiresUtc: holdExpiresUtc);

    private async Task<Reservation> LoadAsync(int id)
    {
        await using var context = _test.Fresh();
        return await context.Reservations
            .Include(reservation => reservation.ReservationStatus)
            .Include(reservation => reservation.StatusHistory)
            .SingleAsync(reservation => reservation.Id == id);
    }

    private async Task<SlotStatus> SlotStatusAsync(DateTime startUtc) =>
        (await _test.AvailabilityService().GetSlotsAsync(_test.Court.Id, Tomorrow, CancellationToken.None))
            .Single(slot => slot.StartUtc == startUtc).Status;

    // API mijenja rezervaciju (novi RowVersion) između čitanja serije i upisa. SQLite ne mijenja RowVersion sam,
    // pa ga ovdje mijenja drugi kontekst.
    private sealed class ConcurrentChangeInterceptor(SqliteTestDatabase database, int reservationId) : SaveChangesInterceptor
    {
        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default)
        {
            await using var competing = database.CreateContext();
            await competing.Database.ExecuteSqlInterpolatedAsync(
                $"UPDATE Reservations SET RowVersion = randomblob(8) WHERE Id = {reservationId}", cancellationToken);
            return result;
        }
    }
}
