using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("users")]
[Authorize]
public class UsersController(IUserService userService) : ControllerBase
{
    [HttpGet("me")]
    public async Task<ActionResult<UserProfileResponse>> GetMe(CancellationToken cancellationToken) =>
        await userService.GetProfileAsync(cancellationToken);

    [HttpGet("me/activity")]
    [Authorize(Roles = AppRoles.User)]
    public async Task<ActionResult<UserActivityResponse>> GetMyActivity(
        [FromQuery] UserActivitySearchObject search, CancellationToken cancellationToken) =>
        await userService.GetActivityAsync(search, cancellationToken);
}
