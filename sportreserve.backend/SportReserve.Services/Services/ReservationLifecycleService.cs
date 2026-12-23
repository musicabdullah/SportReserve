using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.StateMachines;

namespace SportReserve.Services.Services;

// Sistemski prelazi koje pokreće Worker. Jedan poziv obradi jednu seriju u jednom SaveChanges, pa se serija upiše
// cijela ili nikako. Rezervacija koju je API u međuvremenu promijenio daje DbUpdateConcurrencyException (RowVersion).
public class ReservationLifecycleService(SportReserveDbContext context)
{
    public const int BatchSize = 100;

    // Uslov isteka je ovdje, jer state machine sistemu dozvoljava Pending → Cancelled bez uslova.
    public Task<int> ExpireHoldsAsync(DateTime nowUtc, CancellationToken cancellationToken) =>
        ChangeBatchAsync(
            ReservationStatusCodes.Pending,
            ReservationStatusCodes.Cancelled,
            ReservationNotes.HoldExpired,
            reservation => reservation.HoldExpiresUtc <= nowUtc,
            nowUtc,
            cancellationToken);

    public Task<int> CompleteFinishedAsync(DateTime nowUtc, CancellationToken cancellationToken) =>
        ChangeBatchAsync(
            ReservationStatusCodes.Confirmed,
            ReservationStatusCodes.Completed,
            note: null,
            reservation => reservation.EndUtc <= nowUtc,
            nowUtc,
            cancellationToken);

    private async Task<int> ChangeBatchAsync(
        string currentCode,
        string targetCode,
        string? note,
        Expression<Func<Reservation, bool>> isDue,
        DateTime nowUtc,
        CancellationToken cancellationToken)
    {
        var reservations = await context.Reservations
            .Where(reservation => reservation.ReservationStatus.Code == currentCode)
            .Where(isDue)
            .OrderBy(reservation => reservation.Id)
            .Take(BatchSize)
            .ToListAsync(cancellationToken);
        if (reservations.Count == 0)
        {
            return 0;
        }

        var statuses = await SystemStatuses.LoadAsync(context, cancellationToken);
        foreach (var reservation in reservations)
        {
            ReservationStateMachine.ChangeStatus(
                reservation,
                statuses[currentCode],
                statuses[targetCode],
                new StatusChange(StatusChangeActor.System, null, Note: note),
                nowUtc);
        }

        await context.SaveChangesAsync(cancellationToken);
        return reservations.Count;
    }
}
