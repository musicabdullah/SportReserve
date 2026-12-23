using SportReserve.Model.Enums;

namespace SportReserve.Model.Responses;

public record UserActivityItemResponse(
    DateTime OccurredAt,
    UserActivityType Type,
    int ReservationId,
    string ReservationNumber,
    string SportsFacilityName,
    string CourtName,
    string SportName,
    DateTime StartUtc,
    string? Reason);
