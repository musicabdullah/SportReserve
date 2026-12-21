using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

public class PublicFacilityService(SportReserveDbContext context, ICurrentUserService currentUser) : IPublicFacilityService
{
    // Jedno pravilo za listu i detalj: objekat bez aktivnog terena nema šta ponuditi, pa se ne prikazuje ni po ID-u.
    private static readonly Expression<Func<SportsFacility, bool>> IsPublic = facility =>
        facility.IsActive && facility.City.IsActive && facility.Courts.Any(court => court.IsActive);

    public Task<PagedResult<PublicFacilityResponse>> GetPagedAsync(PublicFacilitySearchObject search, CancellationToken cancellationToken)
    {
        var query = context.SportsFacilities.AsNoTracking().Where(IsPublic);

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(facility => facility.Name.Contains(fts));
        }

        if (search.CityId.HasValue)
        {
            var cityId = search.CityId.Value;
            query = query.Where(facility => facility.CityId == cityId);
        }

        if (search.SportId.HasValue || search.MaxPrice.HasValue)
        {
            var sportId = search.SportId;
            var maxPrice = search.MaxPrice;
            query = query.Where(facility => facility.Courts.Any(court => court.IsActive
                && (sportId == null || court.SportId == sportId)
                && (maxPrice == null || court.Price <= maxPrice)));
        }

        // Sortira se nad entitetom, jer EF ne prevodi sortiranje po svojstvu recorda napravljenog konstruktorom.
        query = search.SortBy == FacilitySortBy.Price
            ? query.OrderBy(facility => facility.Courts.Where(court => court.IsActive).Min(court => court.Price))
                .ThenBy(facility => facility.Name).ThenBy(facility => facility.Id)
            : query.OrderBy(facility => facility.Name).ThenBy(facility => facility.Id);

        return query
            .Select(facility => new PublicFacilityResponse(
                facility.Id,
                facility.Name,
                facility.City.Name,
                facility.Address,
                facility.Courts.Where(court => court.IsActive).OrderBy(court => court.Sport.Name).Select(court => court.Sport.Name).ToList(),
                facility.Courts.Count(court => court.IsActive),
                facility.Courts.Where(court => court.IsActive).Min(court => court.Price)))
            .ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<PublicFacilityDetailsResponse> GetDetailsAsync(int id, CancellationToken cancellationToken)
    {
        var details = await context.SportsFacilities
            .AsNoTracking()
            .Where(facility => facility.Id == id)
            .Where(IsPublic)
            .Select(facility => new PublicFacilityDetailsResponse(
                facility.Id,
                facility.Name,
                facility.City.Name,
                facility.Address,
                facility.Description,
                facility.Phone,
                facility.WorkingHours,
                facility.Courts
                    .Where(court => court.IsActive)
                    .OrderBy(court => court.Name)
                    .Select(court => new PublicCourtResponse(
                        court.Id,
                        court.Name,
                        court.Sport.Name,
                        court.SurfaceType.Name,
                        court.CourtType.Name,
                        court.Capacity,
                        court.SlotDurationMinutes,
                        court.Price))
                    .ToList()))
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException("Objekat ne postoji.");

        await RecordViewAsync(id, cancellationToken);
        return details;
    }

    // Signal za preporuke (O6). Dva istovremena otvaranja mogu upisati dva pregleda, što je za signal prihvatljivo.
    private async Task RecordViewAsync(int facilityId, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var since = DateTime.UtcNow.AddMinutes(-FacilityViewRules.DeduplicationMinutes);
        var recentlyViewed = await context.FacilityViews.AnyAsync(
            view => view.UserId == userId && view.SportsFacilityId == facilityId && view.CreatedAt > since, cancellationToken);
        if (recentlyViewed)
        {
            return;
        }

        context.FacilityViews.Add(new FacilityView { UserId = userId, SportsFacilityId = facilityId });
        await context.SaveChangesAsync(cancellationToken);
    }
}
