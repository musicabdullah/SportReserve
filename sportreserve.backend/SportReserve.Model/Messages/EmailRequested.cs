using SportReserve.Model.Enums;

namespace SportReserve.Model.Messages;

// Zahtjev API-ja da Worker pošalje email. Nosi samo ID-eve, a adresu i podatke za tekst Worker čita iz baze.
// Ne logovati cijelu poruku: ispis recorda sadrži i ResetCode.
public record EmailRequested
{
    public required Guid MessageId { get; init; }
    public required EmailType Type { get; init; }
    public required int UserId { get; init; }

    // Obavezan za potvrdu i otkazivanje rezervacije.
    public int? ReservationId { get; init; }

    // Obavezan za reset lozinke. Baza čuva samo hash koda, pa ga Worker ne može pročitati.
    public string? ResetCode { get; init; }
}
