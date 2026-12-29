using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database.Entities;
using static SportReserve.Tests.Reservations.ReservationTestContext;

namespace SportReserve.Tests.Reservations;

public sealed class AdminReservationAndActivityTests : IAsyncLifetime
{
    private ReservationTestContext _test = null!;

    public async Task InitializeAsync() => _test = await CreateAsync();

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task AdminCancel_UpcomingConfirmed_WritesReasonAdminAndPublishesEmailToOwner()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddMinutes(30));
        _test.CurrentUser.UserId = _test.AdminId;

        var cancelled = await _test.AdminService().CancelAsync(
            reservation.Id, new AdminReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None);

        Assert.Equal(ReservationStatusCodes.Cancelled, cancelled.StatusCode);
        var entry = cancelled.History.Last();
        Assert.Equal(StatusChangeActor.Admin, entry.Actor);
        Assert.Equal("Test Korisnik", entry.ChangedByName);
        Assert.Equal("Kvar na terenu", entry.Reason);
        var message = Assert.Single(_test.Publisher.Messages);
        Assert.Equal(EmailType.ReservationCancelled, message.Type);
        Assert.Equal(_test.UserId, message.UserId);

        await using var context = _test.Fresh();
        var history = await context.ReservationStatusHistory.SingleAsync();
        Assert.Equal(_test.AdminId, history.ChangedByUserId);
        Assert.False((await context.Reservations.SingleAsync()).HoldsSlot);
    }

    [Theory]
    [InlineData(ReservationStatusCodes.Pending)]
    [InlineData(ReservationStatusCodes.Completed)]
    [InlineData(ReservationStatusCodes.Cancelled)]
    public async Task AdminCancel_NotConfirmed_IsRejected(string statusCode)
    {
        var reservation = await _test.AddReservationAsync(
            _test.UserId, statusCode, DateTime.UtcNow.AddDays(1), confirmed: statusCode != ReservationStatusCodes.Pending);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => _test.AdminService().CancelAsync(
            reservation.Id, new AdminReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None));

        Assert.Equal("Otkazati se može samo potvrđena predstojeća rezervacija.", exception.Message);
        Assert.Empty(_test.Publisher.Messages);
    }

    [Fact]
    public async Task AdminCancel_StartedReservation_IsRejected()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddMinutes(-5));
        _test.CurrentUser.UserId = _test.AdminId;

        await Assert.ThrowsAsync<BusinessException>(() => _test.AdminService().CancelAsync(
            reservation.Id, new AdminReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None));
    }

    [Fact]
    public async Task AdminCancel_InactiveReason_IsValidationError()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(1));

        var exception = await Assert.ThrowsAsync<ValidationException>(() => _test.AdminService().CancelAsync(
            reservation.Id, new AdminReservationCancelRequest { CancellationReasonId = _test.InactiveReason.Id }, CancellationToken.None));

        Assert.True(exception.Errors.ContainsKey("cancellationReasonId"));
    }

    [Fact]
    public async Task AdminCancel_UnknownReservation_IsNotFound() =>
        await Assert.ThrowsAsync<NotFoundException>(() => _test.AdminService().CancelAsync(
            999, new AdminReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None));

    [Fact]
    public async Task AdditionalStatus_OnCompleted_IsSaved()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, DateTime.UtcNow.AddDays(-1));
        _test.CurrentUser.UserId = _test.AdminId;

        var changed = await _test.AdminService().ChangeStatusAsync(
            reservation.Id, new ReservationStatusChangeRequest { ReservationStatusId = _test.NoShow.Id, Note = " Nije došao " },
            CancellationToken.None);

        Assert.Equal(_test.NoShow.Id, changed.ReservationStatusId);
        Assert.Null(changed.StatusCode);
        Assert.Equal("Nije došao", changed.History.Last().Reason);
        Assert.Empty(_test.Publisher.Messages);
    }

    [Fact]
    public async Task AdditionalStatus_OnConfirmed_IsRejected()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(1));
        _test.CurrentUser.UserId = _test.AdminId;

        await Assert.ThrowsAsync<BusinessException>(() => _test.AdminService().ChangeStatusAsync(
            reservation.Id, new ReservationStatusChangeRequest { ReservationStatusId = _test.NoShow.Id }, CancellationToken.None));
    }

    [Fact]
    public async Task AdditionalStatus_SystemOrInactiveTarget_IsValidationError()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, DateTime.UtcNow.AddDays(-1));
        await using (var context = _test.Fresh())
        {
            context.ReservationStatuses.Add(new ReservationStatus { Name = "Ugašen", Color = "#000000", IsActive = false });
            await context.SaveChangesAsync();
        }

        var inactiveId = await _test.Context.ReservationStatuses.Where(status => status.Name == "Ugašen").Select(status => status.Id).SingleAsync();
        foreach (var statusId in new[] { _test.Statuses[ReservationStatusCodes.Cancelled].Id, inactiveId })
        {
            var exception = await Assert.ThrowsAsync<ValidationException>(() => _test.AdminService().ChangeStatusAsync(
                reservation.Id, new ReservationStatusChangeRequest { ReservationStatusId = statusId }, CancellationToken.None));
            Assert.True(exception.Errors.ContainsKey("reservationStatusId"));
        }
    }

    [Fact]
    public async Task AdminList_DefaultHasOnlyConfirmed_StatusFilterShowsNeverConfirmed()
    {
        var confirmed = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(2), 10));
        var pending = await _test.AddReservationAsync(
            _test.OtherUserId, ReservationStatusCodes.Pending, LocalToUtc(Today.AddDays(2), 11), confirmed: false);
        var expired = await _test.AddReservationAsync(
            _test.OtherUserId, ReservationStatusCodes.Cancelled, LocalToUtc(Today.AddDays(2), 12), confirmed: false);

        Assert.Equal([confirmed.Id], await AdminIdsAsync(new ReservationSearchObject()));
        Assert.Equal(
            [pending.Id],
            await AdminIdsAsync(new ReservationSearchObject { ReservationStatusId = _test.Statuses[ReservationStatusCodes.Pending].Id }));
        Assert.Equal(
            [expired.Id],
            await AdminIdsAsync(new ReservationSearchObject { ReservationStatusId = _test.Statuses[ReservationStatusCodes.Cancelled].Id }));
    }

    [Fact]
    public async Task AdminList_FiltersByUserTextCourtFacilityAndLocalPeriod()
    {
        var mine = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(2), 10));
        var other = await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Confirmed, LocalToUtc(Today.AddDays(3), 10));

        Assert.Equal([mine.Id], await AdminIdsAsync(new ReservationSearchObject { Fts = "mobile@" }));
        Assert.Equal([other.Id, mine.Id], await AdminIdsAsync(new ReservationSearchObject { Fts = "Test Korisnik" }));
        Assert.Equal([other.Id, mine.Id], await AdminIdsAsync(new ReservationSearchObject { CourtId = _test.Court.Id }));
        Assert.Equal([mine.Id], await AdminIdsAsync(new ReservationSearchObject { UserId = _test.UserId }));
        Assert.Empty(await AdminIdsAsync(new ReservationSearchObject { SportsFacilityId = 999 }));
        Assert.Equal(
            [mine.Id],
            await AdminIdsAsync(new ReservationSearchObject { DateFrom = Today.AddDays(2), DateTo = Today.AddDays(2) }));
    }

    [Fact]
    public async Task AdminDetail_IncludesSentNotifications()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(1));
        await using (var context = _test.Fresh())
        {
            context.EmailNotifications.Add(new EmailNotification
            {
                MessageId = Guid.NewGuid(), Type = EmailType.ReservationConfirmed, Status = EmailStatus.Sent,
                RecipientEmail = "mobile@example.com", Attempts = 1, SentAt = DateTime.UtcNow,
                UserId = _test.UserId, ReservationId = reservation.Id,
            });
            await context.SaveChangesAsync();
        }

        var details = await _test.AdminService().GetByIdAsync(reservation.Id, CancellationToken.None);

        var notification = Assert.Single(details.Notifications);
        Assert.Equal(EmailType.ReservationConfirmed, notification.Type);
        Assert.Equal(EmailStatus.Sent, notification.Status);
    }

    [Fact]
    public async Task Activity_ShowsConfirmedCancelledAndCompletedEventsWithSummary()
    {
        var service = _test.ReservationService();

        // Kreirana i otkazana.
        var cancelled = await service.HoldAsync(Hold(Today.AddDays(2), 10), CancellationToken.None);
        await service.ConfirmAsync(cancelled.Id, new ReservationConfirmRequest(), CancellationToken.None);
        await service.CancelAsync(cancelled.Id, new ReservationCancelRequest { CancellationReasonId = _test.Reason.Id }, CancellationToken.None);

        // Kreirana, pa je ostala potvrđena.
        var kept = await service.HoldAsync(Hold(Today.AddDays(3), 10), CancellationToken.None);
        await service.ConfirmAsync(kept.Id, new ReservationConfirmRequest(), CancellationToken.None);

        // Nikad potvrđena: ne ulazi u historiju aktivnosti.
        var abandoned = await service.HoldAsync(Hold(Today.AddDays(4), 10), CancellationToken.None);
        await service.CancelAsync(abandoned.Id, new ReservationCancelRequest(), CancellationToken.None);

        // Završena (Worker, task 19): prelaz u Completed s akterom sistem.
        await using (var context = _test.Fresh())
        {
            await context.Reservations.Where(reservation => reservation.Id == kept.Id)
                .ExecuteUpdateAsync(setters => setters
                    .SetProperty(reservation => reservation.ReservationStatusId, _test.Statuses[ReservationStatusCodes.Completed].Id)
                    .SetProperty(reservation => reservation.HoldsSlot, false));
            context.ReservationStatusHistory.Add(new ReservationStatusHistory
            {
                ReservationId = kept.Id,
                OldStatusId = _test.Statuses[ReservationStatusCodes.Confirmed].Id,
                NewStatusId = _test.Statuses[ReservationStatusCodes.Completed].Id,
                Actor = StatusChangeActor.System,
                CreatedAt = DateTime.UtcNow.AddSeconds(1),
            });
            await context.SaveChangesAsync();
        }

        var activity = await _test.UserService().GetActivityAsync(new UserActivitySearchObject(), CancellationToken.None);

        Assert.Equal(
            [UserActivityType.Completed, UserActivityType.Created, UserActivityType.Cancelled, UserActivityType.Created],
            activity.Activities.Items.Select(item => item.Type));
        Assert.DoesNotContain(activity.Activities.Items, item => item.ReservationId == abandoned.Id);
        Assert.Equal("Kvar na terenu", activity.Activities.Items.Single(item => item.Type == UserActivityType.Cancelled).Reason);
        Assert.Equal(1, activity.Summary.CompletedCount);
        Assert.Equal(1, activity.Summary.CancelledCount);
        Assert.Equal("Tenis", activity.Summary.TopSportName);
    }

    [Fact]
    public async Task Profile_CountsOnlyOwnReservationsThatWereConfirmed()
    {
        var start = DateTime.UtcNow.AddDays(3);
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, start);
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, start.AddHours(2));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, start.AddHours(4), confirmed: false);
        await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Confirmed, start.AddHours(6));

        var profile = await _test.UserService().GetProfileAsync(CancellationToken.None);

        Assert.Equal(2, profile.ReservationCount);
    }

    [Fact]
    public async Task Activity_PeriodOutsideEvents_IsEmptyWithEmptySummary()
    {
        var service = _test.ReservationService();
        var hold = await service.HoldAsync(Hold(Today.AddDays(2), 10), CancellationToken.None);
        await service.ConfirmAsync(hold.Id, new ReservationConfirmRequest(), CancellationToken.None);

        var activity = await _test.UserService().GetActivityAsync(
            new UserActivitySearchObject { DateFrom = Today.AddDays(-10), DateTo = Today.AddDays(-1) }, CancellationToken.None);

        Assert.Empty(activity.Activities.Items);
        Assert.Equal(0, activity.Summary.CompletedCount);
        Assert.Equal(0, activity.Summary.CancelledCount);
        Assert.Null(activity.Summary.TopSportName);
    }

    [Fact]
    public async Task Activity_HasOnlyOwnEvents()
    {
        var service = _test.ReservationService();
        _test.CurrentUser.UserId = _test.OtherUserId;
        var hold = await service.HoldAsync(Hold(Today.AddDays(2), 10), CancellationToken.None);
        await service.ConfirmAsync(hold.Id, new ReservationConfirmRequest(), CancellationToken.None);

        _test.CurrentUser.UserId = _test.UserId;
        var activity = await _test.UserService().GetActivityAsync(new UserActivitySearchObject(), CancellationToken.None);

        Assert.Empty(activity.Activities.Items);
    }

    private ReservationHoldRequest Hold(DateOnly date, int hour) => new() { CourtId = _test.Court.Id, StartUtc = LocalToUtc(date, hour) };

    private async Task<int[]> AdminIdsAsync(ReservationSearchObject search) =>
        (await _test.AdminService().GetPagedAsync(search, CancellationToken.None)).Items.Select(item => item.Id).ToArray();
}
