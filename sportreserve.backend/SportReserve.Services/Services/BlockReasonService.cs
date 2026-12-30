using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class BlockReasonService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<ReferenceResponse, ReferenceSearchObject, BlockReason, ReferenceRequest, ReferenceRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Razlog blokade ne postoji.";

    protected override string Label => "Razlog blokade";

    protected override Expression<Func<BlockReason, bool>> InUse => reason =>
        Context.CourtBlocks.Any(block => block.BlockReasonId == reason.Id);

    protected override async Task BeforeDeleteAsync(BlockReason entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("blokade", await Context.CourtBlocks.CountAsync(block => block.BlockReasonId == entity.Id, cancellationToken)));
}
