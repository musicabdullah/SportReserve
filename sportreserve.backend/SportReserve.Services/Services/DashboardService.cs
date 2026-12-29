using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class DashboardService(SportReserveDbContext context, IOptions<ReservationOptions> options) : IDashboardService
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    // Rezervacija koja nikad nije potvrđena ne ulazi u dashboard.
    private IQueryable<Reservation> ConfirmedReservations =>
        context.Reservations.AsNoTracking().Where(reservation => reservation.ConfirmedAt != null);

    public async Task<DashboardResponse> GetAsync(DashboardSearchObject search, CancellationToken cancellationToken)
    {
        var (from, to) = GetPeriod(search);
        var fromUtc = LocalDates.StartOfDayUtc(from, _timeZone);
        var toUtc = LocalDates.StartOfDayUtc(to.AddDays(1), _timeZone);
        var inPeriod = ConfirmedReservations.Where(
            reservation => reservation.StartUtc >= fromUtc && reservation.StartUtc < toUtc);

        // GroupBy po konstanti daje ukupan i djelimičan broj jednim upitom; prazna tabela nema nijednu grupu.
        var facilities = await context.SportsFacilities
            .GroupBy(_ => 1)
            .Select(group => new { Total = group.Count(), Active = group.Count(facility => facility.IsActive) })
            .FirstOrDefaultAsync(cancellationToken);
        var courts = await context.Courts
            .GroupBy(_ => 1)
            .Select(group => new { Total = group.Count(), Active = group.Count(court => court.IsActive) })
            .FirstOrDefaultAsync(cancellationToken);
        var users = await context.Users
            .Where(user => user.Role.Name == AppRoles.User)
            .GroupBy(_ => 1)
            .Select(group => new
            {
                Total = group.Count(),
                New = group.Count(user => user.CreatedAt >= fromUtc && user.CreatedAt < toUtc),
            })
            .FirstOrDefaultAsync(cancellationToken);

        // UTC datum nije uvijek lokalni dan, pa baza broji po tačnom početku termina, a dani se sabiraju ovdje.
        var starts = await inPeriod
            .GroupBy(reservation => reservation.StartUtc)
            .Select(group => new
            {
                StartUtc = group.Key,
                Total = group.Count(),
                Cancelled = group.Count(reservation => reservation.ReservationStatus.Code == ReservationStatusCodes.Cancelled),
            })
            .ToListAsync(cancellationToken);
        var countByDay = starts
            .GroupBy(start => DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(start.StartUtc, _timeZone)))
            .ToDictionary(group => group.Key, group => group.Sum(start => start.Total));
        var total = starts.Sum(start => start.Total);

        var sports = await inPeriod
            .GroupBy(reservation => new { reservation.Court.SportId, reservation.Court.Sport.Name })
            .Select(group => new { group.Key.Name, Count = group.Count() })
            .OrderByDescending(sport => sport.Count)
            .ThenBy(sport => sport.Name)
            .ToListAsync(cancellationToken);

        var recent = await ConfirmedReservations
            .OrderByDescending(reservation => reservation.CreatedAt)
            .ThenByDescending(reservation => reservation.Id)
            .Select(ReservationProjections.List)
            .Take(DashboardRules.RecentReservationCount)
            .ToListAsync(cancellationToken);

        return new DashboardResponse(
            from,
            to,
            facilities?.Total ?? 0,
            facilities?.Active ?? 0,
            courts?.Total ?? 0,
            courts?.Active ?? 0,
            users?.Total ?? 0,
            users?.New ?? 0,
            total,
            Percentage(starts.Sum(start => start.Cancelled), total),
            Enumerable.Range(0, to.DayNumber - from.DayNumber + 1)
                .Select(from.AddDays)
                .Select(date => new DailyReservationCountResponse(date, countByDay.GetValueOrDefault(date)))
                .ToList(),
            sports.Select(sport => new SportShareResponse(sport.Name, sport.Count, Percentage(sport.Count, total))).ToList(),
            recent);
    }

    private (DateOnly From, DateOnly To) GetPeriod(DashboardSearchObject search)
    {
        if (search is { DateFrom: { } from, DateTo: { } to })
        {
            return (from, to);
        }

        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, _timeZone));
        var firstDay = new DateOnly(today.Year, today.Month, 1);
        return (firstDay, firstDay.AddMonths(1).AddDays(-1));
    }

    private static decimal Percentage(int part, int total) =>
        total == 0 ? 0 : Math.Round(100m * part / total, 1, MidpointRounding.AwayFromZero);
}
