using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Messages;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;

namespace SportReserve.Worker.Emails;

// Sastavlja email iz poruke i trenutnog stanja u bazi.
public class EmailContentBuilder(SportReserveDbContext context, IOptions<ReservationOptions> options)
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    // Null znači da poruci nedostaje obavezan podatak ili da traženi zapis ne postoji, pa ponavljanje ne bi pomoglo.
    public async Task<EmailContent?> BuildAsync(EmailRequested message, string firstName, CancellationToken cancellationToken) =>
        message.Type switch
        {
            EmailType.PasswordReset when !string.IsNullOrEmpty(message.ResetCode) =>
                EmailTemplates.PasswordReset(firstName, message.ResetCode),
            EmailType.ReservationConfirmed => await BuildConfirmedAsync(message, firstName, cancellationToken),
            EmailType.ReservationCancelled => await BuildCancelledAsync(message, firstName, cancellationToken),
            EmailType.AccountDeactivated => EmailTemplates.AccountDeactivated(firstName),
            _ => null,
        };

    private async Task<EmailContent?> BuildConfirmedAsync(
        EmailRequested message, string firstName, CancellationToken cancellationToken)
    {
        var reservation = await FindReservationAsync(message, cancellationToken);
        return reservation is null ? null : EmailTemplates.ReservationConfirmed(firstName, reservation, _timeZone);
    }

    private async Task<EmailContent?> BuildCancelledAsync(
        EmailRequested message, string firstName, CancellationToken cancellationToken)
    {
        var reservation = await FindReservationAsync(message, cancellationToken);
        if (reservation is null)
        {
            return null;
        }

        var cancellation = await context.ReservationStatusHistory
            .Where(history => history.ReservationId == message.ReservationId
                && history.NewStatus.Code == ReservationStatusCodes.Cancelled)
            .OrderByDescending(history => history.Id)
            .Select(history => new CancellationDetails(
                history.Actor, history.CancellationReason != null ? history.CancellationReason.Name : history.Note))
            .FirstOrDefaultAsync(cancellationToken);

        return cancellation is null
            ? null
            : EmailTemplates.ReservationCancelled(firstName, reservation, cancellation, _timeZone);
    }

    // Uslov po korisniku čuva od slanja tuđe rezervacije.
    private Task<ReservationDetails?> FindReservationAsync(EmailRequested message, CancellationToken cancellationToken) =>
        context.Reservations
            .Where(reservation => reservation.Id == message.ReservationId && reservation.UserId == message.UserId)
            .Select(reservation => new ReservationDetails(
                reservation.ReservationNumber,
                reservation.Court.SportsFacility.Name,
                reservation.Court.SportsFacility.Address,
                reservation.Court.Name,
                reservation.StartUtc,
                reservation.EndUtc,
                reservation.Price))
            .FirstOrDefaultAsync(cancellationToken);
}
