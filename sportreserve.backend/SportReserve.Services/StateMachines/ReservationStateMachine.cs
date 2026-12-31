using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.StateMachines;

// Jedino mjesto koje mijenja status rezervacije (prelazi su opisani u README-u, "Reservations"). Uz status održava HoldsSlot i
// ConfirmedAt i dodaje zapis historije, pa API i Worker imaju iste sporedne efekte. Ne čita bazu ni sat.
public static class ReservationStateMachine
{
    public static void Hold(Reservation reservation, ReservationStatus pending, int userId, DateTime nowUtc)
    {
        if (pending.Code != ReservationStatusCodes.Pending)
        {
            throw new InvalidOperationException("Nova rezervacija počinje u statusu na čekanju.");
        }

        reservation.ReservationStatusId = pending.Id;
        reservation.HoldsSlot = true;
        reservation.StatusHistory.Add(new ReservationStatusHistory
        {
            NewStatusId = pending.Id,
            Actor = StatusChangeActor.User,
            ChangedByUserId = userId,
            CreatedAt = nowUtc,
        });
    }

    public static void ChangeStatus(
        Reservation reservation, ReservationStatus current, ReservationStatus target, StatusChange change, DateTime nowUtc)
    {
        if (current.Id != reservation.ReservationStatusId)
        {
            throw new InvalidOperationException("Trenutni status ne odgovara rezervaciji.");
        }

        if ((change.Actor == StatusChangeActor.System) != (change.ChangedByUserId is null))
        {
            throw new InvalidOperationException("Korisnik i administrator moraju biti navedeni, a sistem ne.");
        }

        EnsureAllowed(reservation, current, target, change, nowUtc);

        reservation.ReservationStatusId = target.Id;
        reservation.HoldsSlot = target.Code is ReservationStatusCodes.Pending or ReservationStatusCodes.Confirmed;
        if (target.Code == ReservationStatusCodes.Confirmed)
        {
            reservation.ConfirmedAt = nowUtc;
        }

        reservation.StatusHistory.Add(new ReservationStatusHistory
        {
            OldStatusId = current.Id,
            NewStatusId = target.Id,
            Actor = change.Actor,
            ChangedByUserId = change.ChangedByUserId,
            CancellationReasonId = change.CancellationReasonId,
            Note = change.Note,
            CreatedAt = nowUtc,
        });
    }

    private static void EnsureAllowed(
        Reservation reservation, ReservationStatus current, ReservationStatus target, StatusChange change, DateTime nowUtc)
    {
        switch (current.Code, target.Code, change.Actor)
        {
            case (ReservationStatusCodes.Pending, ReservationStatusCodes.Confirmed, StatusChangeActor.User):
                if (nowUtc >= reservation.HoldExpiresUtc)
                {
                    throw new ConflictException("Vrijeme za potvrdu je isteklo.");
                }

                if (nowUtc >= reservation.StartUtc)
                {
                    throw new ConflictException("Termin je već počeo. Izaberite drugi termin.");
                }

                return;

            case (ReservationStatusCodes.Pending, ReservationStatusCodes.Cancelled, _):
                return;

            case (ReservationStatusCodes.Confirmed, ReservationStatusCodes.Cancelled, StatusChangeActor.User):
                if (nowUtc > reservation.StartUtc.AddHours(-ReservationRules.CancellationDeadlineHours))
                {
                    throw new BusinessException(
                        $"Rezervaciju je moguće otkazati najkasnije {ReservationRules.CancellationDeadlineHours} sata prije početka termina.");
                }

                return;

            case (ReservationStatusCodes.Confirmed, ReservationStatusCodes.Cancelled, StatusChangeActor.Admin):
                if (reservation.StartUtc <= nowUtc)
                {
                    throw new BusinessException("Otkazati se može samo predstojeća rezervacija.");
                }

                if (change.CancellationReasonId is null && string.IsNullOrWhiteSpace(change.Note))
                {
                    throw new BusinessException("Administrator mora navesti razlog otkazivanja.");
                }

                return;

            case (ReservationStatusCodes.Confirmed, ReservationStatusCodes.Completed, StatusChangeActor.System):
                if (reservation.EndUtc > nowUtc)
                {
                    throw new BusinessException("Rezervacija se završava tek kad termin prođe.");
                }

                return;

            // Dodatni status (npr. "Nije se pojavio") nema kod, jer ga je dodao administrator.
            case (ReservationStatusCodes.Completed, null, StatusChangeActor.Admin) when !target.IsSystem:
                return;

            default:
                throw new BusinessException($"Rezervacija u statusu \"{current.Name}\" ne može preći u \"{target.Name}\".");
        }
    }
}
