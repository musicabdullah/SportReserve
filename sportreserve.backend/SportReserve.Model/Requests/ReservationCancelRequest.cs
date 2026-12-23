namespace SportReserve.Model.Requests;

// Korisnik razlog bira po želji.
public class ReservationCancelRequest
{
    public int? CancellationReasonId { get; set; }
}
