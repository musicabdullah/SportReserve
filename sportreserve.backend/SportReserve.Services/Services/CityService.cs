using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class CityService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<CityResponse, ReferenceSearchObject, City, CityRequest, CityRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Grad ne postoji.";

    protected override string Label => "Grad";

    protected override Expression<Func<City, bool>> InUse => city =>
        Context.SportsFacilities.Any(facility => facility.CityId == city.Id)
        || Context.Users.Any(user => user.CityId == city.Id);

    protected override async Task BeforeDeleteAsync(City entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("objekti", await Context.SportsFacilities.CountAsync(facility => facility.CityId == entity.Id, cancellationToken)),
            ("korisnici", await Context.Users.CountAsync(user => user.CityId == entity.Id, cancellationToken)));
}
