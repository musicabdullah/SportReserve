using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

public class UserService(SportReserveDbContext context, ICurrentUserService currentUser, IOptions<ReservationOptions> options)
    : IUserService
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    public async Task<UserProfileResponse> GetProfileAsync(CancellationToken cancellationToken) =>
        await context.Users
            .Where(user => user.Id == currentUser.UserId)
            .SelectProfile()
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Korisnik ne postoji.");

    // Događaji iz historije statusa potvrđenih rezervacija: potvrda je "Rezervacija kreirana", uz otkazivanje i
    // završen termin. Početni zapis na čekanju i dodatni statusi se ne prikazuju.
    public async Task<UserActivityResponse> GetActivityAsync(UserActivitySearchObject search, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var history = context.ReservationStatusHistory
            .AsNoTracking()
            .Where(entry => entry.Reservation.UserId == userId
                && entry.Reservation.ConfirmedAt != null
                && (entry.NewStatus.Code == ReservationStatusCodes.Confirmed
                    || entry.NewStatus.Code == ReservationStatusCodes.Cancelled
                    || entry.NewStatus.Code == ReservationStatusCodes.Completed));

        if (search.DateFrom.HasValue)
        {
            var fromUtc = LocalDates.StartOfDayUtc(search.DateFrom.Value, _timeZone);
            history = history.Where(entry => entry.CreatedAt >= fromUtc);
        }

        if (search.DateTo.HasValue)
        {
            var toUtc = LocalDates.StartOfDayUtc(search.DateTo.Value.AddDays(1), _timeZone);
            history = history.Where(entry => entry.CreatedAt < toUtc);
        }

        var activities = await history
            .OrderByDescending(entry => entry.CreatedAt)
            .ThenByDescending(entry => entry.Id)
            .Select(entry => new UserActivityItemResponse(
                entry.CreatedAt,
                entry.NewStatus.Code == ReservationStatusCodes.Confirmed ? UserActivityType.Created
                    : entry.NewStatus.Code == ReservationStatusCodes.Cancelled ? UserActivityType.Cancelled
                    : UserActivityType.Completed,
                entry.ReservationId,
                entry.Reservation.ReservationNumber,
                entry.Reservation.Court.SportsFacility.Name,
                entry.Reservation.Court.Name,
                entry.Reservation.Court.Sport.Name,
                entry.Reservation.StartUtc,
                entry.CancellationReason != null ? entry.CancellationReason.Name : entry.Note))
            .ToPagedResultAsync(search, cancellationToken);

        var counts = await history
            .GroupBy(entry => entry.NewStatus.Code)
            .Select(group => new { Code = group.Key, Count = group.Count() })
            .ToListAsync(cancellationToken);

        // Najčešći sport među rezervacijama kreiranim u periodu; pri istom broju prvi po nazivu.
        var topSport = await history
            .Where(entry => entry.NewStatus.Code == ReservationStatusCodes.Confirmed)
            .GroupBy(entry => entry.Reservation.Court.Sport.Name)
            .OrderByDescending(group => group.Count())
            .ThenBy(group => group.Key)
            .Select(group => group.Key)
            .FirstOrDefaultAsync(cancellationToken);

        return new UserActivityResponse(
            activities,
            new UserActivitySummaryResponse(
                counts.FirstOrDefault(count => count.Code == ReservationStatusCodes.Completed)?.Count ?? 0,
                counts.FirstOrDefault(count => count.Code == ReservationStatusCodes.Cancelled)?.Count ?? 0,
                topSport));
    }
}
