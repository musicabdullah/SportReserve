namespace SportReserve.Services.Security;

public interface ITokenService
{
    AccessToken Create(int userId, string role);
}

public record AccessToken(string Value, DateTime ExpiresUtc);
