namespace SportReserve.Model.Responses;

public record ReservationStatusResponse(
    int Id,
    string Name,
    string? Code,
    string? Description,
    string Color,
    bool CountsTowardsValue,
    bool IsSystem,
    bool IsActive);
