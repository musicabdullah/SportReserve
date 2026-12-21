namespace SportReserve.Model.Responses;

public record CourtResponse(
    int Id,
    string Name,
    int SportsFacilityId,
    string SportsFacilityName,
    int SportId,
    string SportName,
    int SurfaceTypeId,
    string SurfaceTypeName,
    int CourtTypeId,
    string CourtTypeName,
    int Capacity,
    int SlotDurationMinutes,
    decimal Price,
    bool IsActive);
