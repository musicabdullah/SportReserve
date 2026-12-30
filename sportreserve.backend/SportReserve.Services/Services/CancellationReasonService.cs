using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class CancellationReasonService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<ReferenceResponse, ReferenceSearchObject, CancellationReason, ReferenceRequest, ReferenceRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Razlog otkazivanja ne postoji.";

    protected override string Label => "Razlog otkazivanja";

    protected override Expression<Func<CancellationReason, bool>> InUse => reason =>
        Context.ReservationStatusHistory.Any(history => history.CancellationReasonId == reason.Id);

    protected override async Task BeforeDeleteAsync(CancellationReason entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("otkazivanja", await Context.ReservationStatusHistory.CountAsync(
                history => history.CancellationReasonId == entity.Id, cancellationToken)));
}
