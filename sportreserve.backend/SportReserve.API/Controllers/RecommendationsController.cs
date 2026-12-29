using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Recommendations;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("recommendations")]
[Authorize(Roles = AppRoles.User)]
public class RecommendationsController(IRecommendationService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<IReadOnlyList<RecommendationResponse>>> Get(
        [FromQuery] RecommendationSearchObject search, CancellationToken cancellationToken) =>
        Ok(await service.GetAsync(search, cancellationToken));
}
