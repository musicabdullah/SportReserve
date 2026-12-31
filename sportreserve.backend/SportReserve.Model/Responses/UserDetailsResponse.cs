namespace SportReserve.Model.Responses;

// UpcomingReservationCount su rezervacije koje bi deaktivacija otkazala (i one na čekanju), a ReservationCounts
// broji samo rezervacije koje su bile potvrđene, kao lista rezervacija.
public record UserDetailsResponse(
    int Id,
    string FirstName,
    string LastName,
    string Username,
    string Email,
    string Phone,
    string? CityName,
    bool IsActive,
    DateTime RegisteredAt,
    bool HasImage,
    int UpcomingReservationCount,
    IReadOnlyList<ReservationStatusCountResponse> ReservationCounts);
