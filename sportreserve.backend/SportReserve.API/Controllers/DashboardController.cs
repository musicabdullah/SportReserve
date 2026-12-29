using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("admin/dashboard")]
[Authorize(Roles = AppRoles.Admin)]
public class DashboardController(IDashboardService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<DashboardResponse>> Get(
        [FromQuery] DashboardSearchObject search, CancellationToken cancellationToken) =>
        await service.GetAsync(search, cancellationToken);
}
