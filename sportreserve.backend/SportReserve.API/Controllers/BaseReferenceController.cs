using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Korisnik mobilne aplikacije vidi samo aktivne zapise; administrator filtrira po želji.
public abstract class BaseReferenceController<TModel, TSearch, TInsert, TUpdate>(
    ICRUDService<TModel, TSearch, TInsert, TUpdate> service) : BaseCRUDController<TModel, TSearch, TInsert, TUpdate>(service)
    where TSearch : ReferenceSearchObject
{
    public override Task<ActionResult<PagedResult<TModel>>> Get([FromQuery] TSearch search, CancellationToken cancellationToken)
    {
        if (!User.IsInRole(AppRoles.Admin))
        {
            search.IsActive = true;
        }

        return base.Get(search, cancellationToken);
    }
}
