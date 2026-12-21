using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Code i IsSystem namjerno nisu ovdje: kod sistemskog statusa se ne mijenja, a status koji doda administrator nije sistemski.
public class ReservationStatusRequest : ReferenceRequest
{
    [StringLength(500, ErrorMessage = "Opis može imati najviše 500 znakova.")]
    public string? Description { get; set; }

    [Required(ErrorMessage = "Boja je obavezna.")]
    [RegularExpression("^#[0-9A-Fa-f]{6}$", ErrorMessage = "Boja mora biti u obliku #RRGGBB.")]
    public string Color { get; set; } = string.Empty;

    public bool CountsTowardsValue { get; set; }
}
