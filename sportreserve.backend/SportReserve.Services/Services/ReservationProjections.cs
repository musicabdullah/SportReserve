using System.Linq.Expressions;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

// Isti oblik rezervacije za korisnika i administratora.
internal static class ReservationProjections
{
    public static readonly Expression<Func<Reservation, ReservationResponse>> List = reservation => new ReservationResponse(
        reservation.Id,
        reservation.ReservationNumber,
        reservation.StartUtc,
        reservation.EndUtc,
        reservation.Price,
        reservation.ReservationStatusId,
        reservation.ReservationStatus.Name,
        reservation.ReservationStatus.Code,
        reservation.ReservationStatus.Color,
        reservation.CourtId,
        reservation.Court.Name,
        reservation.Court.Sport.Name,
        reservation.Court.SportsFacilityId,
        reservation.Court.SportsFacility.Name,
        reservation.UserId,
        reservation.User.FirstName + " " + reservation.User.LastName,
        reservation.User.Email);

    // Obavještenja nisu navigacija rezervacije, pa ih administratorski detalj dodaje posebnim upitom.
    public static readonly Expression<Func<Reservation, ReservationDetailsResponse>> Details = reservation => new ReservationDetailsResponse(
        reservation.Id,
        reservation.ReservationNumber,
        reservation.StartUtc,
        reservation.EndUtc,
        reservation.Price,
        reservation.ReservationStatusId,
        reservation.ReservationStatus.Name,
        reservation.ReservationStatus.Code,
        reservation.ReservationStatus.Color,
        reservation.CourtId,
        reservation.Court.Name,
        reservation.Court.Sport.Name,
        reservation.Court.SportsFacilityId,
        reservation.Court.SportsFacility.Name,
        reservation.Court.SportsFacility.Address,
        reservation.Court.SportsFacility.City.Name,
        reservation.UserId,
        reservation.User.FirstName + " " + reservation.User.LastName,
        reservation.User.Email,
        reservation.Note,
        reservation.HoldExpiresUtc,
        reservation.ConfirmedAt,
        reservation.CreatedAt,
        reservation.StartUtc.AddHours(-ReservationRules.CancellationDeadlineHours),
        reservation.StatusHistory
            .OrderBy(history => history.CreatedAt)
            .ThenBy(history => history.Id)
            .Select(history => new ReservationHistoryResponse(
                history.CreatedAt,
                history.OldStatus != null ? history.OldStatus.Name : null,
                history.NewStatus.Name,
                history.NewStatus.Color,
                history.Actor,
                history.ChangedByUser != null ? history.ChangedByUser.FirstName + " " + history.ChangedByUser.LastName : null,
                history.CancellationReason != null ? history.CancellationReason.Name : history.Note))
            .ToList(),
        new List<ReservationNotificationResponse>());
}
