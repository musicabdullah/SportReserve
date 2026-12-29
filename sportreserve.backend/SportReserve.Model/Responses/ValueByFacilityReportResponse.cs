namespace SportReserve.Model.Responses;

// Obračunska vrijednost rezervacija čiji se status uračunava u vrijednost. Polja uz Rows su zbirni red.
public record ValueByFacilityReportResponse(
    DateOnly DateFrom,
    DateOnly DateTo,
    IReadOnlyList<FacilityValueResponse> Rows,
    int ReservationCount,
    decimal TotalValue,
    decimal AverageValue);
