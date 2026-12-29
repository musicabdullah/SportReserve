namespace SportReserve.Services.Services;

public interface ITokenSessionService
{
    Task<bool> IsValidAsync(Guid tokenId, int userId, CancellationToken cancellationToken);
    Task RevokeCurrentAsync();
    void ForgetUserStatus(int userId);
}
