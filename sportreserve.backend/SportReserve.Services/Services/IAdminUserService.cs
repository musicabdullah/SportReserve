using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IAdminUserService
{
    Task<PagedResult<UserResponse>> GetPagedAsync(UserSearchObject search, CancellationToken cancellationToken);

    Task<UserDetailsResponse> GetByIdAsync(int id, CancellationToken cancellationToken);

    Task<UserDetailsResponse> DeactivateAsync(int id, CancellationToken cancellationToken);

    Task<UserDetailsResponse> ActivateAsync(int id, CancellationToken cancellationToken);
}
