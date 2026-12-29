using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;
using SportReserve.Services.Services;

namespace SportReserve.Services.Recommendations;

public class RecommendationService(SportReserveDbContext context, ICurrentUserService currentUser) : IRecommendationService
{
    // Nikad potvrđena i otkazana rezervacija nisu znak interesa.
    private IQueryable<Reservation> KeptReservations => context.Reservations.AsNoTracking().Where(reservation =>
        reservation.ConfirmedAt != null && reservation.ReservationStatus.Code != ReservationStatusCodes.Cancelled);

    public async Task<IReadOnlyList<RecommendationResponse>> GetAsync(
        RecommendationSearchObject search, CancellationToken cancellationToken)
    {
        var since = DateTime.UtcNow.AddDays(-RecommendationRules.PeriodDays);
        var user = await GetUserSignalsAsync(since, cancellationToken);
        var candidates = await GetCandidatesAsync(since, cancellationToken);
        var ranked = RecommendationScorer.Rank(user, candidates).Take(search.Take).ToList();

        var ids = ranked.Select(scored => scored.FacilityId).ToList();
        var facilities = await context.SportsFacilities
            .AsNoTracking()
            .Where(PublicFacilityProjections.IsPublic)
            .Where(facility => ids.Contains(facility.Id))
            .Select(PublicFacilityProjections.List)
            .ToDictionaryAsync(facility => facility.Id, cancellationToken);

        // Objekat koji je administrator upravo deaktivirao između dva upita se izostavlja.
        return ranked
            .Where(scored => facilities.ContainsKey(scored.FacilityId))
            .Select(scored => new RecommendationResponse(facilities[scored.FacilityId], scored.Reasons))
            .ToList();
    }

    private async Task<UserSignals> GetUserSignalsAsync(DateTime since, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var cityId = await context.Users
            .Where(user => user.Id == userId)
            .Select(user => user.CityId)
            .SingleAsync(cancellationToken);

        var reservations = await KeptReservations
            .Where(reservation => reservation.UserId == userId)
            .GroupBy(reservation => new
            {
                reservation.Court.SportsFacilityId,
                reservation.Court.SportsFacility.CityId,
                reservation.Court.SportId,
            })
            .Select(group => new ReservationSignal(
                group.Key.SportsFacilityId,
                group.Key.CityId,
                group.Key.SportId,
                group.Count(),
                group.Sum(reservation => reservation.Price)))
            .ToListAsync(cancellationToken);

        var views = await context.FacilityViews
            .Where(view => view.UserId == userId && view.CreatedAt >= since)
            .GroupBy(view => view.SportsFacilityId)
            .Select(group => new { FacilityId = group.Key, Count = group.Count() })
            .ToDictionaryAsync(group => group.FacilityId, group => group.Count, cancellationToken);

        return new UserSignals(cityId, reservations, views);
    }

    private async Task<IReadOnlyList<FacilityCandidate>> GetCandidatesAsync(DateTime since, CancellationToken cancellationToken)
    {
        var recentReservations = await KeptReservations
            .Where(reservation => reservation.ConfirmedAt >= since)
            .GroupBy(reservation => reservation.Court.SportsFacilityId)
            .Select(group => new { FacilityId = group.Key, Count = group.Count() })
            .ToDictionaryAsync(group => group.FacilityId, group => group.Count, cancellationToken);

        var facilities = await context.SportsFacilities
            .AsNoTracking()
            .Where(PublicFacilityProjections.IsPublic)
            .Select(facility => new
            {
                facility.Id,
                facility.Name,
                facility.CityId,
                CityName = facility.City.Name,
                Courts = facility.Courts
                    .Where(court => court.IsActive)
                    .Select(court => new CandidateCourt(court.SportId, court.Sport.Name, court.Price))
                    .ToList(),
            })
            .ToListAsync(cancellationToken);

        return facilities
            .Select(facility => new FacilityCandidate(
                facility.Id,
                facility.Name,
                facility.CityId,
                facility.CityName,
                facility.Courts,
                recentReservations.GetValueOrDefault(facility.Id)))
            .ToList();
    }
}
