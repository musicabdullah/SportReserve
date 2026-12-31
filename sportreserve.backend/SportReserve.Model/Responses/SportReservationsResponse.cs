namespace SportReserve.Model.Responses;

// ActiveCount su sve neotkazane rezervacije, i one s dodatnim statusom.
public record SportReservationsResponse(
    string SportName,
    int TotalCount,
    int ActiveCount,
    int CancelledCount,
    decimal CancelledPercentage,
    decimal SharePercentage);
