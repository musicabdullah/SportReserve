using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Nema izmjene ličnih podataka: korisnik ih mijenja sam, preko users/me.
[ApiController]
[Route("users")]
[Authorize(Roles = AppRoles.Admin)]
public class AdminUsersController(IAdminUserService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<UserResponse>>> Get(
        [FromQuery] UserSearchObject search, CancellationToken cancellationToken) =>
        await service.GetPagedAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public async Task<ActionResult<UserDetailsResponse>> GetById(int id, CancellationToken cancellationToken) =>
        await service.GetByIdAsync(id, cancellationToken);

    [HttpPost("{id:int}/deactivate")]
    public async Task<ActionResult<UserDetailsResponse>> Deactivate(int id, CancellationToken cancellationToken) =>
        await service.DeactivateAsync(id, cancellationToken);

    [HttpPost("{id:int}/activate")]
    public async Task<ActionResult<UserDetailsResponse>> Activate(int id, CancellationToken cancellationToken) =>
        await service.ActivateAsync(id, cancellationToken);
}
