using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class CityRequest : ReferenceRequest
{
    [Required(ErrorMessage = "Poštanski broj je obavezan.")]
    [StringLength(10, ErrorMessage = "Poštanski broj može imati najviše 10 znakova.")]
    public string PostalCode { get; set; } = string.Empty;
}
