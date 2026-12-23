using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IUserService
{
    Task<UserProfileResponse> GetProfileAsync(CancellationToken cancellationToken);

    Task<UserActivityResponse> GetActivityAsync(UserActivitySearchObject search, CancellationToken cancellationToken);
}
