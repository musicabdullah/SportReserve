namespace SportReserve.Model.Constants;

// Napomene koje sistem upisuje u historiju statusa. Seed, API i Worker pišu isti tekst.
public static class ReservationNotes
{
    public const string HoldExpired = "Rezervacija nije potvrđena na vrijeme";
    public const string ReplacedByAnotherSlot = "Izabran drugi termin";
}
