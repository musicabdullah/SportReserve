using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Messages;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Messaging;
using SportReserve.Services.Security;
using SportReserve.Services.StateMachines;

namespace SportReserve.Services.Services;

public class AdminReservationService(
    SportReserveDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IOptions<ReservationOptions> options,
    ILogger<AdminReservationService> logger) : IAdminReservationService
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    // Bez filtera statusa lista ima samo potvrđene rezervacije. Filter statusa ("Na čekanju", "Otkazana") pokazuje
    // i rezervacije koje nikad nisu potvrđene.
    public Task<PagedResult<ReservationResponse>> GetPagedAsync(ReservationSearchObject search, CancellationToken cancellationToken)
    {
        var query = context.Reservations.AsNoTracking();

        if (search.ReservationStatusId.HasValue)
        {
            var statusId = search.ReservationStatusId.Value;
            query = query.Where(reservation => reservation.ReservationStatusId == statusId);
        }
        else
        {
            query = query.Where(reservation => reservation.ConfirmedAt != null);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(reservation => reservation.User.FirstName.Contains(fts)
                || reservation.User.LastName.Contains(fts)
                || (reservation.User.FirstName + " " + reservation.User.LastName).Contains(fts)
                || reservation.User.Email.Contains(fts));
        }

        if (search.UserId.HasValue)
        {
            var userId = search.UserId.Value;
            query = query.Where(reservation => reservation.UserId == userId);
        }

        if (search.SportsFacilityId.HasValue)
        {
            var facilityId = search.SportsFacilityId.Value;
            query = query.Where(reservation => reservation.Court.SportsFacilityId == facilityId);
        }

        if (search.CourtId.HasValue)
        {
            var courtId = search.CourtId.Value;
            query = query.Where(reservation => reservation.CourtId == courtId);
        }

        if (search.DateFrom.HasValue)
        {
            var fromUtc = LocalDates.StartOfDayUtc(search.DateFrom.Value, _timeZone);
            query = query.Where(reservation => reservation.StartUtc >= fromUtc);
        }

        if (search.DateTo.HasValue)
        {
            var toUtc = LocalDates.StartOfDayUtc(search.DateTo.Value.AddDays(1), _timeZone);
            query = query.Where(reservation => reservation.StartUtc < toUtc);
        }

        return query
            .OrderByDescending(reservation => reservation.StartUtc)
            .ThenByDescending(reservation => reservation.Id)
            .Select(ReservationProjections.List)
            .ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<ReservationDetailsResponse> GetByIdAsync(int id, CancellationToken cancellationToken)
    {
        var details = await context.Reservations
            .AsNoTracking()
            .Where(reservation => reservation.Id == id)
            .Select(ReservationProjections.Details)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(ReservationService.NotFoundMessage);

        var notifications = await context.EmailNotifications
            .AsNoTracking()
            .Where(notification => notification.ReservationId == id)
            .OrderBy(notification => notification.CreatedAt)
            .ThenBy(notification => notification.Id)
            .Select(notification => new ReservationNotificationResponse(
                notification.Type,
                notification.Status,
                notification.RecipientEmail,
                notification.Attempts,
                notification.CreatedAt,
                notification.SentAt))
            .ToListAsync(cancellationToken);

        return details with { Notifications = notifications };
    }

    // Administrator otkazuje samo potvrđenu predstojeću rezervaciju, uz razlog, i korisnik dobija email (PR-5).
    // Rezervaciju na čekanju otkazuje samo deaktivacija korisnika.
    public async Task<ReservationDetailsResponse> CancelAsync(
        int id, AdminReservationCancelRequest request, CancellationToken cancellationToken)
    {
        var adminId = currentUser.UserId;
        var reservation = await FindAsync(id, cancellationToken);
        if (reservation.ReservationStatus.Code != ReservationStatusCodes.Confirmed)
        {
            throw new BusinessException("Otkazati se može samo potvrđena predstojeća rezervacija.");
        }

        if (!await ReferenceChecks.IsActiveAsync<CancellationReason>(context, request.CancellationReasonId, cancellationToken))
        {
            ReferenceChecks.ThrowIfAny(new()
            {
                ["cancellationReasonId"] = ["Izabrani razlog otkazivanja ne postoji ili nije aktivan."],
            });
        }

        var statuses = await SystemStatuses.LoadAsync(context, cancellationToken);
        ReservationStateMachine.ChangeStatus(
            reservation,
            reservation.ReservationStatus,
            statuses[ReservationStatusCodes.Cancelled],
            new StatusChange(StatusChangeActor.Admin, adminId, request.CancellationReasonId),
            DateTime.UtcNow);
        await SaveAsync(cancellationToken);

        logger.LogInformation("Administrator {AdminId} je otkazao rezervaciju {ReservationId}.", adminId, reservation.Id);
        await publisher.PublishAsync(new EmailRequested
        {
            MessageId = Guid.NewGuid(),
            Type = EmailType.ReservationCancelled,
            UserId = reservation.UserId,
            ReservationId = reservation.Id,
        });
        return await GetByIdAsync(reservation.Id, cancellationToken);
    }

    // Dodatni status (npr. "Nije se pojavio") je status koji je dodao administrator, pa nije sistemski.
    public async Task<ReservationDetailsResponse> ChangeStatusAsync(
        int id, ReservationStatusChangeRequest request, CancellationToken cancellationToken)
    {
        var adminId = currentUser.UserId;
        var reservation = await FindAsync(id, cancellationToken);
        var target = await context.ReservationStatuses.FirstOrDefaultAsync(
            status => status.Id == request.ReservationStatusId && status.IsActive && !status.IsSystem, cancellationToken)
            ?? throw new ValidationException(ValidationException.DefaultMessage, new Dictionary<string, string[]>
            {
                ["reservationStatusId"] = ["Izabrani status ne postoji, nije aktivan ili je sistemski."],
            });

        ReservationStateMachine.ChangeStatus(
            reservation,
            reservation.ReservationStatus,
            target,
            new StatusChange(
                StatusChangeActor.Admin, adminId, Note: string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim()),
            DateTime.UtcNow);
        await SaveAsync(cancellationToken);

        logger.LogInformation(
            "Administrator {AdminId} je rezervaciji {ReservationId} dodijelio status {StatusId}.", adminId, reservation.Id, target.Id);
        return await GetByIdAsync(reservation.Id, cancellationToken);
    }

    private async Task<Reservation> FindAsync(int id, CancellationToken cancellationToken) =>
        await context.Reservations
            .Include(reservation => reservation.ReservationStatus)
            .FirstOrDefaultAsync(reservation => reservation.Id == id, cancellationToken)
        ?? throw new NotFoundException(ReservationService.NotFoundMessage);

    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new ConflictException(ReservationService.ChangedMessage);
        }
    }
}
