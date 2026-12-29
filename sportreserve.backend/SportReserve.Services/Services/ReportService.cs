using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class ReportService(SportReserveDbContext context, IOptions<ReservationOptions> options) : IReportService
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    public async Task<ReservationsBySportReportResponse> GetReservationsBySportAsync(
        ReportSearchObject search, CancellationToken cancellationToken)
    {
        var (from, to, fromUtc, toUtc) = LocalDates.GetPeriod(search, _timeZone);

        var sports = await ConfirmedReservations(search, fromUtc, toUtc)
            .GroupBy(reservation => new { reservation.Court.SportId, reservation.Court.Sport.Name })
            .Select(group => new
            {
                group.Key.Name,
                Total = group.Count(),
                Cancelled = group.Count(reservation => reservation.ReservationStatus.Code == ReservationStatusCodes.Cancelled),
            })
            .OrderByDescending(sport => sport.Total)
            .ThenBy(sport => sport.Name)
            .ToListAsync(cancellationToken);
        var total = sports.Sum(sport => sport.Total);
        var cancelled = sports.Sum(sport => sport.Cancelled);

        return new ReservationsBySportReportResponse(
            from,
            to,
            sports
                .Select(sport => new SportReservationsResponse(
                    sport.Name,
                    sport.Total,
                    sport.Total - sport.Cancelled,
                    sport.Cancelled,
                    Percentages.Of(sport.Cancelled, sport.Total),
                    Percentages.Of(sport.Total, total)))
                .ToList(),
            total,
            total - cancelled,
            cancelled,
            Percentages.Of(cancelled, total));
    }

    public async Task<ValueByFacilityReportResponse> GetValueByFacilityAsync(
        ReportSearchObject search, CancellationToken cancellationToken)
    {
        var (from, to, fromUtc, toUtc) = LocalDates.GetPeriod(search, _timeZone);

        // Naziv objekta nije jedinstven, pa se grupiše i po ID-u.
        var facilities = await ConfirmedReservations(search, fromUtc, toUtc)
            .Where(reservation => reservation.ReservationStatus.CountsTowardsValue)
            .GroupBy(reservation => new
            {
                reservation.Court.SportsFacilityId,
                reservation.Court.SportsFacility.Name,
                CityName = reservation.Court.SportsFacility.City.Name,
            })
            .Select(group => new
            {
                group.Key.SportsFacilityId,
                group.Key.Name,
                group.Key.CityName,
                Count = group.Count(),
                Value = group.Sum(reservation => reservation.Price),
            })
            .OrderByDescending(facility => facility.Value)
            .ThenBy(facility => facility.Name)
            .ThenBy(facility => facility.SportsFacilityId)
            .ToListAsync(cancellationToken);
        var count = facilities.Sum(facility => facility.Count);
        var value = facilities.Sum(facility => facility.Value);

        return new ValueByFacilityReportResponse(
            from,
            to,
            facilities
                .Select(facility => new FacilityValueResponse(
                    facility.Name,
                    facility.CityName,
                    facility.Count,
                    facility.Value,
                    Average(facility.Value, facility.Count),
                    Percentages.Of(facility.Value, value)))
                .ToList(),
            count,
            value,
            Average(value, count));
    }

    // Rezervacija koja nikad nije potvrđena ne ulazi u izvještaje.
    private IQueryable<Reservation> ConfirmedReservations(ReportSearchObject search, DateTime fromUtc, DateTime toUtc)
    {
        var query = context.Reservations.AsNoTracking().Where(
            reservation => reservation.ConfirmedAt != null && reservation.StartUtc >= fromUtc && reservation.StartUtc < toUtc);
        return search.CityId is { } cityId
            ? query.Where(reservation => reservation.Court.SportsFacility.CityId == cityId)
            : query;
    }

    private static decimal Average(decimal value, int count) =>
        count == 0 ? 0 : Math.Round(value / count, 2, MidpointRounding.AwayFromZero);
}
