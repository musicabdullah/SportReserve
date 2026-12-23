using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class AdminReservationCancelRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Razlog otkazivanja je obavezan.")]
    public int CancellationReasonId { get; set; }
}
