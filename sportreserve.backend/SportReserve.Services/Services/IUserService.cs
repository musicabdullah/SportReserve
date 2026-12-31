using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IUserService
{
    Task<UserProfileResponse> GetProfileAsync(CancellationToken cancellationToken);

    Task<UserProfileResponse> UpdateProfileAsync(ProfileUpdateRequest request, CancellationToken cancellationToken);

    Task ChangePasswordAsync(ChangePasswordRequest request, CancellationToken cancellationToken);

    Task UpdateImageAsync(Stream image, string? contentType, CancellationToken cancellationToken);

    Task<ProfileImageResponse> GetMyImageAsync(CancellationToken cancellationToken);

    Task<ProfileImageResponse> GetImageAsync(int userId, CancellationToken cancellationToken);

    Task<UserActivityResponse> GetActivityAsync(UserActivitySearchObject search, CancellationToken cancellationToken);
}
