namespace SportReserve.Model.Responses;

// Slika se čita posebnim endpointom; ovdje je samo podatak da postoji.
public record UserProfileResponse(
    string FirstName,
    string LastName,
    string Username,
    string Email,
    string Phone,
    string? CityName,
    string Role,
    int? CityId,
    DateTime RegisteredAt,
    int ReservationCount,
    bool HasImage);
