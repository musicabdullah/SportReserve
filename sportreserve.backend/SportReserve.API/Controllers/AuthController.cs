using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("auth")]
[Authorize]
public class AuthController(
    IAuthService authService,
    IPasswordResetService passwordResetService,
    ITokenSessionService tokenSessionService) : ControllerBase
{
    [HttpPost("register")]
    [AllowAnonymous]
    [ProducesResponseType<AuthResponse>(StatusCodes.Status201Created)]
    public async Task<ActionResult<AuthResponse>> Register(RegisterRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await authService.RegisterAsync(request, cancellationToken));

    [HttpPost("login")]
    [AllowAnonymous]
    public async Task<ActionResult<AuthResponse>> Login(LoginRequest request, CancellationToken cancellationToken) =>
        await authService.LoginAsync(request, cancellationToken);

    [HttpPost("forgot-password")]
    [AllowAnonymous]
    public async Task<ActionResult<MessageResponse>> ForgotPassword(ForgotPasswordRequest request, CancellationToken cancellationToken)
    {
        await passwordResetService.ForgotPasswordAsync(request, cancellationToken);
        return new MessageResponse(
            "Ako postoji aktivan račun s ovim emailom, poslali smo na njega šestocifreni kod. " +
            $"Novi kod možete zatražiti nakon {PasswordResetRules.NewCodeDelaySeconds} sekundi.");
    }

    [HttpPost("reset-password")]
    [AllowAnonymous]
    public async Task<ActionResult<MessageResponse>> ResetPassword(ResetPasswordRequest request, CancellationToken cancellationToken)
    {
        await passwordResetService.ResetPasswordAsync(request, cancellationToken);
        return new MessageResponse("Lozinka je promijenjena. Prijavite se novom lozinkom.");
    }

    [HttpPost("logout")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Logout()
    {
        await tokenSessionService.RevokeCurrentAsync();
        return NoContent();
    }
}
