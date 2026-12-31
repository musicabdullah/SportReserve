namespace SportReserve.Model.Responses;

public record AuthResponse(string Token, DateTime ExpiresUtc, UserProfileResponse User);
