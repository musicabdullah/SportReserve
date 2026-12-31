namespace SportReserve.Model.Responses;

public record PublicFacilityDetailsResponse(
    int Id,
    string Name,
    string CityName,
    string Address,
    string? Description,
    string Phone,
    string WorkingHours,
    IReadOnlyList<PublicCourtResponse> Courts);
