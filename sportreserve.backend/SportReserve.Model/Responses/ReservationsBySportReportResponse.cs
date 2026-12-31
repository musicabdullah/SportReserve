namespace SportReserve.Model.Responses;

// Broje se samo rezervacije koje su bile potvrđene, uključujući kasnije otkazane. Polja uz Rows su zbirni red.
public record ReservationsBySportReportResponse(
    DateOnly DateFrom,
    DateOnly DateTo,
    IReadOnlyList<SportReservationsResponse> Rows,
    int TotalCount,
    int ActiveCount,
    int CancelledCount,
    decimal CancelledPercentage);
