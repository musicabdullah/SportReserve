namespace SportReserve.Model.Constants;

// Nepromjenjivi kodovi sistemskih statusa. Naziv i boju statusa mijenja administrator, pa se logika veže samo za kod.
public static class ReservationStatusCodes
{
    public const string Pending = "Pending";
    public const string Confirmed = "Confirmed";
    public const string Completed = "Completed";
    public const string Cancelled = "Cancelled";
}
