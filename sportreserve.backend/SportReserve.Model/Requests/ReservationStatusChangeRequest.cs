using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Dodatni status završene rezervacije (npr. "Nije se pojavio").
public class ReservationStatusChangeRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Status je obavezan.")]
    public int ReservationStatusId { get; set; }

    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? Note { get; set; }
}
