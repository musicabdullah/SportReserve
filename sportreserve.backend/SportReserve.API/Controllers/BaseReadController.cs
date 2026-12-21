using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Ruta je na konkretnom controlleru. Čitanje je za svakog prijavljenog korisnika.
[ApiController]
[Authorize]
public abstract class BaseReadController<TModel, TSearch>(IReadService<TModel, TSearch> service) : ControllerBase
    where TSearch : BaseSearchObject
{
    [HttpGet]
    public virtual async Task<ActionResult<PagedResult<TModel>>> Get([FromQuery] TSearch search, CancellationToken cancellationToken) =>
        await service.GetPagedAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public async Task<ActionResult<TModel>> GetById(int id, CancellationToken cancellationToken) =>
        await service.GetByIdAsync(id, cancellationToken);
}
