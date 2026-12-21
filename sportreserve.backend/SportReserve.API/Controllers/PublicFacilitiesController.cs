using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("facilities/public")]
[Authorize]
public class PublicFacilitiesController(IPublicFacilityService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<PublicFacilityResponse>>> Get(
        [FromQuery] PublicFacilitySearchObject search, CancellationToken cancellationToken) =>
        await service.GetPagedAsync(search, cancellationToken);

    // Otvaranje detalja se bilježi kao pregled objekta (signal za preporuke).
    [HttpGet("{id:int}")]
    public async Task<ActionResult<PublicFacilityDetailsResponse>> GetById(int id, CancellationToken cancellationToken) =>
        await service.GetDetailsAsync(id, cancellationToken);
}
