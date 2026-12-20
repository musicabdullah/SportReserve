using SportReserve.Model.Responses;

namespace SportReserve.Services.Services;

public interface IUserService
{
    Task<UserProfileResponse> GetProfileAsync(CancellationToken cancellationToken);
}
