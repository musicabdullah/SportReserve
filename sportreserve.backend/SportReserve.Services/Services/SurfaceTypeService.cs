using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class SurfaceTypeService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<ReferenceResponse, ReferenceSearchObject, SurfaceType, ReferenceRequest, ReferenceRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Vrsta podloge ne postoji.";

    protected override string Label => "Vrsta podloge";

    protected override Expression<Func<SurfaceType, bool>> InUse => surface =>
        Context.Courts.Any(court => court.SurfaceTypeId == surface.Id);

    protected override async Task BeforeDeleteAsync(SurfaceType entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("tereni", await Context.Courts.CountAsync(court => court.SurfaceTypeId == entity.Id, cancellationToken)));
}
