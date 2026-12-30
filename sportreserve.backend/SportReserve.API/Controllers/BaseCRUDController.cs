using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Pisanje je samo za administratora.
public abstract class BaseCRUDController<TModel, TSearch, TInsert, TUpdate>(
    ICRUDService<TModel, TSearch, TInsert, TUpdate> service) : BaseReadController<TModel, TSearch>(service)
    where TSearch : BaseSearchObject
{
    [HttpGet("used-ids")]
    [Authorize(Roles = AppRoles.Admin)]
    public async Task<ActionResult<IReadOnlyList<int>>> GetUsedIds(
        [FromQuery] UsedIdsSearchObject search, CancellationToken cancellationToken) =>
        Ok(await service.GetUsedIdsAsync(search, cancellationToken));

    [HttpPost]
    [Authorize(Roles = AppRoles.Admin)]
    [ProducesResponseType(StatusCodes.Status201Created)]
    public async Task<ActionResult<TModel>> Insert(TInsert request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await service.InsertAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    [Authorize(Roles = AppRoles.Admin)]
    public async Task<ActionResult<TModel>> Update(int id, TUpdate request, CancellationToken cancellationToken) =>
        await service.UpdateAsync(id, request, cancellationToken);

    [HttpDelete("{id:int}")]
    [Authorize(Roles = AppRoles.Admin)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await service.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
