using SportReserve.Model.Requests;

namespace SportReserve.Services.Services;

public interface IPasswordResetService
{
    Task ForgotPasswordAsync(ForgotPasswordRequest request, CancellationToken cancellationToken);
    Task ResetPasswordAsync(ResetPasswordRequest request, CancellationToken cancellationToken);
}
