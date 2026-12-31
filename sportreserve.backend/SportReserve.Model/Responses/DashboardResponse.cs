namespace SportReserve.Model.Responses;

// Broje se samo rezervacije koje su bile potvrđene, uključujući kasnije otkazane. Posljednje rezervacije ne zavise od perioda.
public record DashboardResponse(
    DateOnly DateFrom,
    DateOnly DateTo,
    int FacilityCount,
    int ActiveFacilityCount,
    int CourtCount,
    int ActiveCourtCount,
    int UserCount,
    int NewUserCount,
    int ReservationCount,
    decimal CancelledPercentage,
    IReadOnlyList<DailyReservationCountResponse> ReservationsByDay,
    IReadOnlyList<SportShareResponse> ReservationsBySport,
    IReadOnlyList<ReservationResponse> RecentReservations);
