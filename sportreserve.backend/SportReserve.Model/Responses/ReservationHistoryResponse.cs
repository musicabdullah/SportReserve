using SportReserve.Model.Enums;

namespace SportReserve.Model.Responses;

// Reason je naziv razloga otkazivanja iz šifarnika ili napomena (razlog koji daje sistem).
public record ReservationHistoryResponse(
    DateTime ChangedAt,
    string? OldStatusName,
    string NewStatusName,
    string NewStatusColor,
    StatusChangeActor Actor,
    string? ChangedByName,
    string? Reason);
