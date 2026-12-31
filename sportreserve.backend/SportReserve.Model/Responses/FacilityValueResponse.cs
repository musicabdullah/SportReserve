namespace SportReserve.Model.Responses;

public record FacilityValueResponse(
    string FacilityName,
    string CityName,
    int ReservationCount,
    decimal TotalValue,
    decimal AverageValue,
    decimal SharePercentage);
