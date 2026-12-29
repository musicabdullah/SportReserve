using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Messages;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Messaging;
using SportReserve.Services.Security;
using SportReserve.Services.StateMachines;

namespace SportReserve.Services.Services;

// Pregled i (de)aktivacija korisnika mobilne aplikacije. Administrator se ovdje ponaša kao nepostojeći, pa niko ne
// može zaključati sam sebe.
public class AdminUserService(
    SportReserveDbContext context,
    ICurrentUserService currentUser,
    ITokenSessionService tokenSessions,
    IMessagePublisher publisher,
    ILogger<AdminUserService> logger) : IAdminUserService
{
    private const string NotFoundMessage = "Korisnik ne postoji.";

    private IQueryable<User> AppUsers => context.Users.Where(user => user.Role.Name == AppRoles.User);

    public Task<PagedResult<UserResponse>> GetPagedAsync(UserSearchObject search, CancellationToken cancellationToken)
    {
        var query = AppUsers.AsNoTracking();

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(user => user.FirstName.Contains(fts)
                || user.LastName.Contains(fts)
                || (user.FirstName + " " + user.LastName).Contains(fts)
                || user.Email.Contains(fts));
        }

        if (search.CityId.HasValue)
        {
            var cityId = search.CityId.Value;
            query = query.Where(user => user.CityId == cityId);
        }

        if (search.IsActive.HasValue)
        {
            var isActive = search.IsActive.Value;
            query = query.Where(user => user.IsActive == isActive);
        }

        return query
            .OrderBy(user => user.LastName)
            .ThenBy(user => user.FirstName)
            .ThenBy(user => user.Id)
            .Select(user => new UserResponse(
                user.Id,
                user.FirstName,
                user.LastName,
                user.Email,
                user.Phone,
                user.City == null ? null : user.City.Name,
                user.IsActive,
                user.CreatedAt,
                user.ProfileImage != null))
            .ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<UserDetailsResponse> GetByIdAsync(int id, CancellationToken cancellationToken)
    {
        var upcoming = context.Reservations.Where(UpcomingActive(id, DateTime.UtcNow));
        var details = await AppUsers
            .Where(user => user.Id == id)
            .Select(user => new UserDetailsResponse(
                user.Id,
                user.FirstName,
                user.LastName,
                user.Username,
                user.Email,
                user.Phone,
                user.City == null ? null : user.City.Name,
                user.IsActive,
                user.CreatedAt,
                user.ProfileImage != null,
                upcoming.Count(),
                new List<ReservationStatusCountResponse>()))
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

        var counts = await context.Reservations
            .Where(reservation => reservation.UserId == id && reservation.ConfirmedAt != null)
            .GroupBy(reservation => new { reservation.ReservationStatus.Name, reservation.ReservationStatus.Color })
            .OrderBy(group => group.Key.Name)
            .Select(group => new ReservationStatusCountResponse(group.Key.Name, group.Key.Color, group.Count()))
            .ToListAsync(cancellationToken);

        return details with { ReservationCounts = counts };
    }

    // Uslovna izmjena računa ujedno zaključava red korisnika do kraja transakcije: zadržavanje, potvrda i otkazivanje
    // istog korisnika čekaju, a druga istovremena deaktivacija ne mijenja nijedan red (PR-10).
    public async Task<UserDetailsResponse> DeactivateAsync(int id, CancellationToken cancellationToken)
    {
        var adminId = currentUser.UserId;
        var nowUtc = DateTime.UtcNow;
        int cancelledCount;

        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            await SetActiveAsync(id, isActive: false, "Račun je već deaktiviran.", nowUtc, cancellationToken);
            cancelledCount = await CancelUpcomingAsync(id, adminId, nowUtc, cancellationToken);
            await transaction.CommitAsync(CancellationToken.None);
        }

        tokenSessions.ForgetUserStatus(id);
        logger.LogInformation(
            "Administrator {AdminId} je deaktivirao korisnika {UserId}, otkazano rezervacija: {CancelledCount}.",
            adminId, id, cancelledCount);
        await publisher.PublishAsync(new EmailRequested
        {
            MessageId = Guid.NewGuid(),
            Type = EmailType.AccountDeactivated,
            UserId = id,
        });
        return await GetByIdAsync(id, CancellationToken.None);
    }

    // Aktivacija vraća samo pristup; otkazane rezervacije ostaju otkazane.
    public async Task<UserDetailsResponse> ActivateAsync(int id, CancellationToken cancellationToken)
    {
        await SetActiveAsync(id, isActive: true, "Račun je već aktivan.", DateTime.UtcNow, cancellationToken);

        tokenSessions.ForgetUserStatus(id);
        logger.LogInformation("Administrator {AdminId} je aktivirao korisnika {UserId}.", currentUser.UserId, id);
        return await GetByIdAsync(id, CancellationToken.None);
    }

    // ExecuteUpdate, da se uz korisnika ne učitava i njegova slika. Zato se ModifiedAt postavlja ručno.
    private async Task SetActiveAsync(
        int id, bool isActive, string unchangedMessage, DateTime nowUtc, CancellationToken cancellationToken)
    {
        var updatedRows = await AppUsers
            .Where(user => user.Id == id && user.IsActive != isActive)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(user => user.IsActive, isActive)
                .SetProperty(user => user.ModifiedAt, nowUtc), cancellationToken);
        if (updatedRows > 0)
        {
            return;
        }

        if (!await AppUsers.AnyAsync(user => user.Id == id, cancellationToken))
        {
            throw new NotFoundException(NotFoundMessage);
        }

        throw new BusinessException(unchangedMessage);
    }

    private async Task<int> CancelUpcomingAsync(int userId, int adminId, DateTime nowUtc, CancellationToken cancellationToken)
    {
        var reservations = await context.Reservations
            .Include(reservation => reservation.ReservationStatus)
            .Where(UpcomingActive(userId, nowUtc))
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
                reservation.ReservationStatus,
                statuses[ReservationStatusCodes.Cancelled],
                new StatusChange(StatusChangeActor.Admin, adminId, Note: ReservationNotes.AccountDeactivated),
                nowUtc);
        }

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            // Npr. Worker je upravo otkazao isteklu rezervaciju. Bez commita račun ostaje aktivan.
            throw new ConflictException("Rezervacija korisnika je upravo promijenjena. Pokušajte ponovo.");
        }

        return reservations.Count;
    }

    // Termin koji je počeo se ne otkazuje; završava ga Worker.
    private static Expression<Func<Reservation, bool>> UpcomingActive(int userId, DateTime nowUtc) =>
        reservation => reservation.UserId == userId && reservation.HoldsSlot && reservation.StartUtc > nowUtc;
}
