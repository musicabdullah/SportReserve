using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class FacilityService(SportReserveDbContext context, IMapper mapper)
    : BaseCRUDService<FacilityResponse, FacilitySearchObject, SportsFacility, FacilityRequest, FacilityRequest>(context, mapper)
{
    protected override string NotFoundMessage => "Objekat ne postoji.";

    protected override Expression<Func<SportsFacility, bool>> InUse => facility =>
        Context.Courts.Any(court => court.SportsFacilityId == facility.Id);

    // Potvrda rezervacije zaključava red terena, pa ne može proći između provjere rezervacija i deaktivacije objekta.
    public override async Task<FacilityResponse> UpdateAsync(int id, FacilityRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = await Context.Database.BeginTransactionAsync(cancellationToken);
        await RowLocks.LockFacilityCourtsAsync(Context, id, cancellationToken);
        var result = await base.UpdateAsync(id, request, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    protected override IQueryable<SportsFacility> AddFilter(IQueryable<SportsFacility> query, FacilitySearchObject search)
    {
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(facility => facility.Name.Contains(fts) || facility.Address.Contains(fts));
        }

        if (search.CityId.HasValue)
        {
            var cityId = search.CityId.Value;
            query = query.Where(facility => facility.CityId == cityId);
        }

        if (search.SportId.HasValue)
        {
            var sportId = search.SportId.Value;
            query = query.Where(facility => facility.Courts.Any(court => court.SportId == sportId));
        }

        if (search.IsActive.HasValue)
        {
            var isActive = search.IsActive.Value;
            query = query.Where(facility => facility.IsActive == isActive);
        }

        return query;
    }

    protected override IQueryable<SportsFacility> ApplyOrdering(IQueryable<SportsFacility> query) =>
        query.OrderBy(facility => facility.Name).ThenBy(facility => facility.Id);

    protected override async Task BeforeInsertAsync(SportsFacility entity, FacilityRequest request, CancellationToken cancellationToken) =>
        await ThrowIfCityInactiveAsync(request.CityId, cancellationToken);

    // Grad se provjerava samo kad se mijenja, da se objekat s kasnije deaktiviranim gradom i dalje može urediti.
    protected override async Task BeforeUpdateAsync(SportsFacility entity, FacilityRequest request, CancellationToken cancellationToken)
    {
        if (request.CityId != entity.CityId)
        {
            await ThrowIfCityInactiveAsync(request.CityId, cancellationToken);
        }

        if (entity.IsActive && !request.IsActive)
        {
            var now = DateTime.UtcNow;
            var upcoming = await Context.Reservations.CountAsync(
                reservation => reservation.Court.SportsFacilityId == entity.Id
                    && reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed
                    && reservation.StartUtc > now,
                cancellationToken);
            if (upcoming > 0)
            {
                throw new BusinessException(
                    $"Objekat {entity.Name} se ne može deaktivirati jer ima predstojeće potvrđene rezervacije ({upcoming}). Prvo ih otkažite.");
            }
        }
    }

    // Pregledi objekta nisu "upotreba": brišu se s objektom u istom SaveChanges, pa u istoj transakciji.
    protected override async Task BeforeDeleteAsync(SportsFacility entity, CancellationToken cancellationToken)
    {
        ThrowIfInUse(
            $"Objekat {entity.Name}",
            ("tereni", await Context.Courts.CountAsync(court => court.SportsFacilityId == entity.Id, cancellationToken)));

        Context.FacilityViews.RemoveRange(
            await Context.FacilityViews.Where(view => view.SportsFacilityId == entity.Id).ToListAsync(cancellationToken));
    }

    protected override Task<FacilityResponse> MapResultAsync(SportsFacility entity, CancellationToken cancellationToken) =>
        GetByIdAsync(entity.Id, cancellationToken);

    private async Task ThrowIfCityInactiveAsync(int cityId, CancellationToken cancellationToken)
    {
        var errors = new Dictionary<string, string[]>();
        if (!await ReferenceChecks.IsActiveAsync<City>(Context, cityId, cancellationToken))
        {
            errors["cityId"] = ["Izabrani grad ne postoji ili nije aktivan."];
        }

        ReferenceChecks.ThrowIfAny(errors);
    }
}
