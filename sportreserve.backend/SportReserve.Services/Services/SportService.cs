using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class SportService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<SportResponse, ReferenceSearchObject, Sport, SportRequest, SportRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Sport ne postoji.";

    protected override string Label => "Sport";

    protected override Expression<Func<Sport, bool>> InUse => sport =>
        Context.Courts.Any(court => court.SportId == sport.Id);

    // Neaktivan sport s aktivnim terenom bi ostavio teren koji se nudi za rezervaciju, a sport se ne vidi u filterima.
    protected override async Task BeforeUpdateAsync(Sport entity, SportRequest request, CancellationToken cancellationToken)
    {
        await base.BeforeUpdateAsync(entity, request, cancellationToken);

        if (entity.IsActive && !request.IsActive)
        {
            var activeCourts = await Context.Courts.CountAsync(court => court.SportId == entity.Id && court.IsActive, cancellationToken);
            if (activeCourts > 0)
            {
                throw new BusinessException($"Sport {entity.Name} se ne može deaktivirati dok ima aktivnih terena ({activeCourts}).");
            }
        }
    }

    protected override async Task BeforeDeleteAsync(Sport entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("tereni", await Context.Courts.CountAsync(court => court.SportId == entity.Id, cancellationToken)));
}
