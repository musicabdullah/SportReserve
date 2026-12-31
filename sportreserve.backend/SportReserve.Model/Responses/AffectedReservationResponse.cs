namespace SportReserve.Model.Responses;

// Aktivna rezervacija zbog koje je blokada odbijena. Klijent vrijeme prikazuje u lokalnoj zoni.
public record AffectedReservationResponse(
    string ReservationNumber,
    string UserFullName,
    DateTime StartUtc,
    DateTime EndUtc);
