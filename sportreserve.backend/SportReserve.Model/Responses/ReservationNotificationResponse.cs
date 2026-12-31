using SportReserve.Model.Enums;

namespace SportReserve.Model.Responses;

public record ReservationNotificationResponse(
    EmailType Type,
    EmailStatus Status,
    string RecipientEmail,
    int Attempts,
    DateTime CreatedAt,
    DateTime? SentAt);
