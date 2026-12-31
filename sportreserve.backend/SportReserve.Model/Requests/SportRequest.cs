using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class SportRequest : ReferenceRequest
{
    [StringLength(500, ErrorMessage = "Opis može imati najviše 500 znakova.")]
    public string? Description { get; set; }
}
