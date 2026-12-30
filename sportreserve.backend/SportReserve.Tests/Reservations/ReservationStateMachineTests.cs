using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.StateMachines;

namespace SportReserve.Tests.Reservations;

public class ReservationStateMachineTests
{
    private const int UserId = 7;
    private const int AdminId = 1;

    private static readonly DateTime Now = new(2026, 12, 23, 12, 0, 0, DateTimeKind.Utc);

    private static readonly ReservationStatus Pending = Status(1, ReservationStatusCodes.Pending);
    private static readonly ReservationStatus Confirmed = Status(2, ReservationStatusCodes.Confirmed);
    private static readonly ReservationStatus Completed = Status(3, ReservationStatusCodes.Completed);
    private static readonly ReservationStatus Cancelled = Status(4, ReservationStatusCodes.Cancelled);
    private static readonly ReservationStatus NoShow = new() { Id = 5, Name = "Nije se pojavio", IsSystem = false };

    private static readonly Dictionary<string, ReservationStatus> Statuses = new()
    {
        ["Pending"] = Pending,
        ["Confirmed"] = Confirmed,
        ["Completed"] = Completed,
        ["Cancelled"] = Cancelled,
        ["NoShow"] = NoShow,
    };

    private static readonly StatusChange ByUser = new(StatusChangeActor.User, UserId);
    private static readonly StatusChange ByAdmin = new(StatusChangeActor.Admin, AdminId, CancellationReasonId: 3);
    private static readonly StatusChange BySystem = new(StatusChangeActor.System, null, Note: "Sistem");

    [Fact]
    public void Hold_StartsPendingHoldingSlotWithFirstHistoryEntry()
    {
        var reservation = new Reservation();

        ReservationStateMachine.Hold(reservation, Pending, UserId, Now);

        Assert.Equal(Pending.Id, reservation.ReservationStatusId);
        Assert.True(reservation.HoldsSlot);
        var history = Assert.Single(reservation.StatusHistory);
        Assert.Null(history.OldStatusId);
        Assert.Equal(Pending.Id, history.NewStatusId);
        Assert.Equal(StatusChangeActor.User, history.Actor);
        Assert.Equal(UserId, history.ChangedByUserId);
        Assert.Equal(Now, history.CreatedAt);
    }

    [Fact]
    public void Hold_WithOtherStatus_Throws() =>
        Assert.Throws<InvalidOperationException>(() => ReservationStateMachine.Hold(new Reservation(), Confirmed, UserId, Now));

    [Fact]
    public void Confirm_BeforeHoldExpires_ConfirmsAndKeepsSlot()
    {
        var reservation = Reservation(Pending, holdExpiresUtc: Now.AddSeconds(1));

        ReservationStateMachine.ChangeStatus(reservation, Pending, Confirmed, ByUser, Now);

        Assert.Equal(Confirmed.Id, reservation.ReservationStatusId);
        Assert.True(reservation.HoldsSlot);
        Assert.Equal(Now, reservation.ConfirmedAt);
        AssertHistory(reservation, Pending, Confirmed, StatusChangeActor.User, UserId);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-60)]
    public void Confirm_AtOrAfterHoldExpiry_IsConflict(int secondsFromNow)
    {
        var reservation = Reservation(Pending, holdExpiresUtc: Now.AddSeconds(secondsFromNow));

        var exception = Assert.Throws<ConflictException>(
            () => ReservationStateMachine.ChangeStatus(reservation, Pending, Confirmed, ByUser, Now));

        Assert.Equal("Vrijeme za potvrdu je isteklo.", exception.Message);
        Assert.Equal(Pending.Id, reservation.ReservationStatusId);
        Assert.Empty(reservation.StatusHistory);
    }

    [Fact]
    public void Confirm_SecondBeforeStart_Confirms()
    {
        var reservation = Reservation(Pending, startUtc: Now.AddSeconds(1));

        ReservationStateMachine.ChangeStatus(reservation, Pending, Confirmed, ByUser, Now);

        Assert.Equal(Confirmed.Id, reservation.ReservationStatusId);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-240)]
    public void Confirm_AtOrAfterStart_IsConflict(int secondsFromNow)
    {
        var reservation = Reservation(Pending, startUtc: Now.AddSeconds(secondsFromNow));

        var exception = Assert.Throws<ConflictException>(
            () => ReservationStateMachine.ChangeStatus(reservation, Pending, Confirmed, ByUser, Now));

        Assert.Equal("Termin je već počeo. Izaberite drugi termin.", exception.Message);
        Assert.Equal(Pending.Id, reservation.ReservationStatusId);
        Assert.Empty(reservation.StatusHistory);
    }

    [Theory]
    [InlineData(StatusChangeActor.User)]
    [InlineData(StatusChangeActor.Admin)]
    [InlineData(StatusChangeActor.System)]
    public void CancelPending_IsAllowedForEveryActorAndReleasesSlot(StatusChangeActor actor)
    {
        var reservation = Reservation(Pending, startUtc: Now.AddMinutes(30));
        var change = actor switch
        {
            StatusChangeActor.User => ByUser,
            StatusChangeActor.Admin => ByAdmin,
            _ => BySystem,
        };

        ReservationStateMachine.ChangeStatus(reservation, Pending, Cancelled, change, Now);

        Assert.Equal(Cancelled.Id, reservation.ReservationStatusId);
        Assert.False(reservation.HoldsSlot);
        Assert.Null(reservation.ConfirmedAt);
        AssertHistory(reservation, Pending, Cancelled, actor, change.ChangedByUserId);
    }

    [Fact]
    public void UserCancelsConfirmed_ExactlyAtDeadline_IsAllowed()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddHours(ReservationRules.CancellationDeadlineHours));

        ReservationStateMachine.ChangeStatus(reservation, Confirmed, Cancelled, ByUser with { CancellationReasonId = 2 }, Now);

        Assert.Equal(Cancelled.Id, reservation.ReservationStatusId);
        Assert.False(reservation.HoldsSlot);
        Assert.Equal(2, reservation.StatusHistory.Single().CancellationReasonId);
    }

    [Fact]
    public void UserCancelsConfirmed_OneHourFiftyNineMinutesBefore_IsRejected()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddHours(1).AddMinutes(59));

        var exception = Assert.Throws<BusinessException>(
            () => ReservationStateMachine.ChangeStatus(reservation, Confirmed, Cancelled, ByUser, Now));

        Assert.Equal("Rezervaciju je moguće otkazati najkasnije 2 sata prije početka termina.", exception.Message);
        Assert.True(reservation.HoldsSlot);
    }

    [Fact]
    public void AdminCancelsUpcomingConfirmed_WithReason_IsAllowedInsideUserDeadline()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddMinutes(10));

        ReservationStateMachine.ChangeStatus(reservation, Confirmed, Cancelled, ByAdmin, Now);

        Assert.False(reservation.HoldsSlot);
        AssertHistory(reservation, Confirmed, Cancelled, StatusChangeActor.Admin, AdminId);
    }

    [Fact]
    public void AdminCancelsConfirmed_WithNoteOnly_IsAllowed()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddDays(1));

        ReservationStateMachine.ChangeStatus(
            reservation, Confirmed, Cancelled, new StatusChange(StatusChangeActor.Admin, AdminId, Note: "Deaktivacija"), Now);

        Assert.Equal("Deaktivacija", reservation.StatusHistory.Single().Note);
    }

    [Fact]
    public void AdminCancelsStartedConfirmed_IsRejected()
    {
        var reservation = Reservation(Confirmed, startUtc: Now);

        var exception = Assert.Throws<BusinessException>(
            () => ReservationStateMachine.ChangeStatus(reservation, Confirmed, Cancelled, ByAdmin, Now));

        Assert.Equal("Otkazati se može samo predstojeća rezervacija.", exception.Message);
    }

    [Fact]
    public void AdminCancelsConfirmed_WithoutReason_IsRejected()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddDays(1));

        Assert.Throws<BusinessException>(() => ReservationStateMachine.ChangeStatus(
            reservation, Confirmed, Cancelled, new StatusChange(StatusChangeActor.Admin, AdminId, Note: " "), Now));
    }

    [Fact]
    public void SystemCompletesConfirmed_AfterEnd()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddHours(-1));

        ReservationStateMachine.ChangeStatus(reservation, Confirmed, Completed, BySystem, Now);

        Assert.Equal(Completed.Id, reservation.ReservationStatusId);
        Assert.False(reservation.HoldsSlot);
        AssertHistory(reservation, Confirmed, Completed, StatusChangeActor.System, null);
    }

    [Fact]
    public void SystemCompletesConfirmed_BeforeEnd_IsRejected()
    {
        var reservation = Reservation(Confirmed, startUtc: Now.AddMinutes(-30));

        Assert.Throws<BusinessException>(() => ReservationStateMachine.ChangeStatus(reservation, Confirmed, Completed, BySystem, Now));
    }

    [Fact]
    public void AdminSetsAdditionalStatusOnCompleted()
    {
        var reservation = Reservation(Completed, startUtc: Now.AddDays(-1));

        ReservationStateMachine.ChangeStatus(reservation, Completed, NoShow, ByAdmin with { CancellationReasonId = null }, Now);

        Assert.Equal(NoShow.Id, reservation.ReservationStatusId);
        Assert.False(reservation.HoldsSlot);
        AssertHistory(reservation, Completed, NoShow, StatusChangeActor.Admin, AdminId);
    }

    // Svaki par (iz, u, akter) koji state machine ne dozvoljava.
    [Theory]
    [InlineData("Pending", "Pending", StatusChangeActor.User)]
    [InlineData("Pending", "Confirmed", StatusChangeActor.Admin)]
    [InlineData("Pending", "Confirmed", StatusChangeActor.System)]
    [InlineData("Pending", "Completed", StatusChangeActor.System)]
    [InlineData("Pending", "NoShow", StatusChangeActor.Admin)]
    [InlineData("Confirmed", "Pending", StatusChangeActor.User)]
    [InlineData("Confirmed", "Confirmed", StatusChangeActor.User)]
    [InlineData("Confirmed", "Cancelled", StatusChangeActor.System)]
    [InlineData("Confirmed", "Completed", StatusChangeActor.User)]
    [InlineData("Confirmed", "Completed", StatusChangeActor.Admin)]
    [InlineData("Confirmed", "NoShow", StatusChangeActor.Admin)]
    [InlineData("Completed", "Cancelled", StatusChangeActor.User)]
    [InlineData("Completed", "Cancelled", StatusChangeActor.Admin)]
    [InlineData("Completed", "Confirmed", StatusChangeActor.Admin)]
    [InlineData("Completed", "Pending", StatusChangeActor.Admin)]
    [InlineData("Completed", "NoShow", StatusChangeActor.User)]
    [InlineData("Completed", "NoShow", StatusChangeActor.System)]
    [InlineData("Cancelled", "Pending", StatusChangeActor.User)]
    [InlineData("Cancelled", "Confirmed", StatusChangeActor.User)]
    [InlineData("Cancelled", "Cancelled", StatusChangeActor.Admin)]
    [InlineData("Cancelled", "Completed", StatusChangeActor.System)]
    [InlineData("Cancelled", "NoShow", StatusChangeActor.Admin)]
    [InlineData("NoShow", "Completed", StatusChangeActor.Admin)]
    [InlineData("NoShow", "Cancelled", StatusChangeActor.Admin)]
    [InlineData("NoShow", "NoShow", StatusChangeActor.Admin)]
    public void TransitionOutsideTable_IsRejected(string from, string to, StatusChangeActor actor)
    {
        var current = Statuses[from];
        var target = Statuses[to];
        var reservation = Reservation(current, startUtc: Now.AddDays(-1), holdExpiresUtc: Now.AddDays(1));
        var change = actor == StatusChangeActor.System ? BySystem : new StatusChange(actor, UserId, CancellationReasonId: 3);

        var exception = Assert.Throws<BusinessException>(
            () => ReservationStateMachine.ChangeStatus(reservation, current, target, change, Now));

        Assert.Equal($"Rezervacija u statusu \"{current.Name}\" ne može preći u \"{target.Name}\".", exception.Message);
        Assert.Equal(current.Id, reservation.ReservationStatusId);
        Assert.Empty(reservation.StatusHistory);
    }

    [Fact]
    public void AdditionalStatusCannotBeSystemStatus()
    {
        var reservation = Reservation(Completed, startUtc: Now.AddDays(-1));

        Assert.Throws<BusinessException>(() => ReservationStateMachine.ChangeStatus(reservation, Completed, Cancelled, ByAdmin, Now));
    }

    [Fact]
    public void InconsistentActor_Throws()
    {
        var reservation = Reservation(Pending);

        Assert.Throws<InvalidOperationException>(() => ReservationStateMachine.ChangeStatus(
            reservation, Pending, Cancelled, new StatusChange(StatusChangeActor.System, UserId), Now));
        Assert.Throws<InvalidOperationException>(() => ReservationStateMachine.ChangeStatus(
            reservation, Pending, Cancelled, new StatusChange(StatusChangeActor.User, null), Now));
    }

    [Fact]
    public void CurrentStatusNotMatchingReservation_Throws() =>
        Assert.Throws<InvalidOperationException>(
            () => ReservationStateMachine.ChangeStatus(Reservation(Pending), Confirmed, Cancelled, ByUser, Now));

    private static ReservationStatus Status(int id, string code) => new() { Id = id, Name = code, Code = code, IsSystem = true };

    private static Reservation Reservation(ReservationStatus status, DateTime? startUtc = null, DateTime? holdExpiresUtc = null)
    {
        var start = startUtc ?? Now.AddDays(1);
        return new Reservation
        {
            ReservationStatusId = status.Id,
            StartUtc = start,
            EndUtc = start.AddHours(1),
            HoldExpiresUtc = holdExpiresUtc ?? Now.AddMinutes(10),
            HoldsSlot = status.Code is ReservationStatusCodes.Pending or ReservationStatusCodes.Confirmed,
        };
    }

    private static void AssertHistory(
        Reservation reservation, ReservationStatus from, ReservationStatus to, StatusChangeActor actor, int? changedBy)
    {
        var history = Assert.Single(reservation.StatusHistory);
        Assert.Equal(from.Id, history.OldStatusId);
        Assert.Equal(to.Id, history.NewStatusId);
        Assert.Equal(actor, history.Actor);
        Assert.Equal(changedBy, history.ChangedByUserId);
        Assert.Equal(Now, history.CreatedAt);
    }
}
