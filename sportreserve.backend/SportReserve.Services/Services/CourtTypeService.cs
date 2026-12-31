using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class CourtTypeService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<ReferenceResponse, ReferenceSearchObject, CourtType, ReferenceRequest, ReferenceRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Tip terena ne postoji.";

    protected override string Label => "Tip terena";

    protected override Expression<Func<CourtType, bool>> InUse => type =>
        Context.Courts.Any(court => court.CourtTypeId == type.Id);

    protected override async Task BeforeDeleteAsync(CourtType entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("tereni", await Context.Courts.CountAsync(court => court.CourtTypeId == entity.Id, cancellationToken)));
}
