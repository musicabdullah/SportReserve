using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.Requests;

public class FacilityRequest
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [StringLength(150, ErrorMessage = "Naziv može imati najviše 150 znakova.")]
    public string Name { get; set; } = string.Empty;

    [Required(ErrorMessage = "Adresa je obavezna.")]
    [StringLength(200, ErrorMessage = "Adresa može imati najviše 200 znakova.")]
    public string Address { get; set; } = string.Empty;

    [StringLength(1000, ErrorMessage = "Opis može imati najviše 1000 znakova.")]
    public string? Description { get; set; }

    [Required(ErrorMessage = "Telefon je obavezan.")]
    [StringLength(20, ErrorMessage = "Telefon može imati najviše 20 znakova.")]
    [RegularExpression(AccountRules.PhonePattern, ErrorMessage = AccountRules.PhoneMessage)]
    public string Phone { get; set; } = string.Empty;

    [Required(ErrorMessage = "Radno vrijeme je obavezno.")]
    [StringLength(100, ErrorMessage = "Radno vrijeme može imati najviše 100 znakova.")]
    public string WorkingHours { get; set; } = string.Empty;

    [Range(1, int.MaxValue, ErrorMessage = "Grad je obavezan.")]
    public int CityId { get; set; }

    public bool IsActive { get; set; } = true;
}
