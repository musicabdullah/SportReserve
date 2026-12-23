using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Zadržavanje termina: teren i početak termina tačno kako ih je vratio GET /courts/{id}/slots.
public class ReservationHoldRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Teren je obavezan.")]
    public int CourtId { get; set; }

    [Required(ErrorMessage = "Početak termina je obavezan.")]
    public DateTime? StartUtc { get; set; }
}
