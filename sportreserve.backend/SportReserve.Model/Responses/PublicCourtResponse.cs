namespace SportReserve.Model.Responses;

public record PublicCourtResponse(
    int Id,
    string Name,
    string SportName,
    string SurfaceTypeName,
    string CourtTypeName,
    int Capacity,
    int SlotDurationMinutes,
    decimal Price);
