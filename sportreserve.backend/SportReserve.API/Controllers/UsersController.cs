using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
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

    [HttpPut("me")]
    [Authorize(Roles = AppRoles.User)]
    public async Task<ActionResult<UserProfileResponse>> UpdateMe(ProfileUpdateRequest request, CancellationToken cancellationToken) =>
        await userService.UpdateProfileAsync(request, cancellationToken);

    [HttpPut("me/password")]
    [Authorize(Roles = AppRoles.User)]
    public async Task<IActionResult> ChangeMyPassword(ChangePasswordRequest request, CancellationToken cancellationToken)
    {
        await userService.ChangePasswordAsync(request, cancellationToken);
        return NoContent();
    }

    [HttpPut("me/image")]
    [Authorize(Roles = AppRoles.User)]
    [RequestSizeLimit(ProfileImageRules.MaxRequestBytes)]
    public async Task<IActionResult> UpdateMyImage(
        [Required(ErrorMessage = ProfileImageRules.RequiredMessage)] IFormFile? image, CancellationToken cancellationToken)
    {
        await using var content = image!.OpenReadStream();
        await userService.UpdateImageAsync(content, image.ContentType, cancellationToken);
        return NoContent();
    }

    [HttpGet("me/image")]
    [Authorize(Roles = AppRoles.User)]
    public async Task<IActionResult> GetMyImage(CancellationToken cancellationToken)
    {
        var image = await userService.GetMyImageAsync(cancellationToken);
        return File(image.Content, image.ContentType);
    }

    // Tuđu sliku vidi samo administrator; korisnik svoju čita preko me/image.
    [HttpGet("{id:int}/image")]
    [Authorize(Roles = AppRoles.Admin)]
    public async Task<IActionResult> GetImage(int id, CancellationToken cancellationToken)
    {
        var image = await userService.GetImageAsync(id, cancellationToken);
        return File(image.Content, image.ContentType);
    }

    [HttpGet("me/activity")]
    [Authorize(Roles = AppRoles.User)]
    public async Task<ActionResult<UserActivityResponse>> GetMyActivity(
        [FromQuery] UserActivitySearchObject search, CancellationToken cancellationToken) =>
        await userService.GetActivityAsync(search, cancellationToken);
}
