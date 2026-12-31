namespace SportReserve.Model.Responses;

// Sportovi, broj terena i najniža cijena su izvedeni samo iz aktivnih terena.
public record PublicFacilityResponse(
    int Id,
    string Name,
    string CityName,
    string Address,
    IReadOnlyList<string> Sports,
    int CourtCount,
    decimal MinPrice)
{
    // Upit vraća sport svakog aktivnog terena, sortirano; ovdje ostaje svaki sport jednom (nekoliko naziva, u memoriji).
    public IReadOnlyList<string> Sports { get; } = Sports.Distinct().ToList();
}
