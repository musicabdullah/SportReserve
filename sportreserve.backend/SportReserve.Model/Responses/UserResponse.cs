namespace SportReserve.Model.Responses;

// Red liste korisnika za administratora. Slika se čita posebnim endpointom.
public record UserResponse(
    int Id,
    string FirstName,
    string LastName,
    string Email,
    string Phone,
    string? CityName,
    bool IsActive,
    DateTime RegisteredAt,
    bool HasImage);
