using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class ReservationConfirmRequest
{
    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? Note { get; set; }
}
