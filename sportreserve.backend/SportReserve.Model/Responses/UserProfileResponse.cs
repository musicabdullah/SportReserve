namespace SportReserve.Model.Responses;

public record UserProfileResponse(
    string FirstName,
    string LastName,
    string Username,
    string Email,
    string Phone,
    string? CityName,
    string Role);
