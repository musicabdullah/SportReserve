using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class CityRequest : ReferenceRequest
{
    [Required(ErrorMessage = "Poštanski broj je obavezan.")]
    [RegularExpression("^[0-9]{5}$", ErrorMessage = "Poštanski broj ima tačno 5 cifara.")]
    public string PostalCode { get; set; } = string.Empty;
}
