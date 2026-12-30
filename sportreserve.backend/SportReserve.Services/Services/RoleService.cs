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

// Registracija i prijava traže sistemske role po nazivu iz AppRoles, pa se one ne brišu, ne preimenuju i ne deaktiviraju.
public class RoleService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<RoleResponse, ReferenceSearchObject, Role, ReferenceRequest, ReferenceRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Rola ne postoji.";

    protected override string Label => "Rola";

    protected override Expression<Func<Role, bool>> InUse => role =>
        Context.Users.Any(user => user.RoleId == role.Id);

    protected override async Task BeforeUpdateAsync(Role entity, ReferenceRequest request, CancellationToken cancellationToken)
    {
        await base.BeforeUpdateAsync(entity, request, cancellationToken);

        if (entity.IsSystem && request.Name != entity.Name)
        {
            throw new BusinessException("Sistemskoj roli se ne može promijeniti naziv.");
        }

        if (entity.IsSystem && !request.IsActive)
        {
            throw new BusinessException("Sistemska rola se ne može deaktivirati.");
        }
    }

    protected override async Task BeforeDeleteAsync(Role entity, CancellationToken cancellationToken)
    {
        if (entity.IsSystem)
        {
            throw new BusinessException("Sistemska rola se ne može obrisati.");
        }

        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("korisnici", await Context.Users.CountAsync(user => user.RoleId == entity.Id, cancellationToken)));
    }
}
