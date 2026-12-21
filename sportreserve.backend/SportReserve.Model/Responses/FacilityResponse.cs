namespace SportReserve.Model.Responses;

// Sportovi i broj terena su izvedeni iz svih terena objekta.
public record FacilityResponse(
    int Id,
    string Name,
    int CityId,
    string CityName,
    string Address,
    string? Description,
    string Phone,
    string WorkingHours,
    bool IsActive,
    IReadOnlyList<string> Sports,
    int CourtCount)
{
    // Upit vraća sport svakog terena, sortirano; ovdje ostaje svaki sport jednom (nekoliko naziva, u memoriji).
    public IReadOnlyList<string> Sports { get; } = Sports.Distinct().ToList();
}
