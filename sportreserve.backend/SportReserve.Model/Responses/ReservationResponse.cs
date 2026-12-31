namespace SportReserve.Model.Responses;

// Stavka liste rezervacija (mobilna "Moje rezervacije" i desktop tabela). Klijent vrijeme prikazuje u lokalnoj zoni.
public record ReservationResponse(
    int Id,
    string ReservationNumber,
    DateTime StartUtc,
    DateTime EndUtc,
    decimal Price,
    int ReservationStatusId,
    string StatusName,
    string? StatusCode,
    string StatusColor,
    int CourtId,
    string CourtName,
    string SportName,
    int SportsFacilityId,
    string SportsFacilityName,
    int UserId,
    string UserFullName,
    string UserEmail);
