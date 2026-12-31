using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.Requests;

// Email i korisničko ime služe za prijavu i ne mijenjaju se.
public class ProfileUpdateRequest
{
    [Required(ErrorMessage = "Ime je obavezno.")]
    [StringLength(50, ErrorMessage = "Ime može imati najviše 50 znakova.")]
    public string FirstName { get; set; } = string.Empty;

    [Required(ErrorMessage = "Prezime je obavezno.")]
    [StringLength(50, ErrorMessage = "Prezime može imati najviše 50 znakova.")]
    public string LastName { get; set; } = string.Empty;

    [Required(ErrorMessage = "Telefon je obavezan.")]
    [StringLength(20, ErrorMessage = "Telefon može imati najviše 20 znakova.")]
    [RegularExpression(AccountRules.PhonePattern, ErrorMessage = AccountRules.PhoneMessage)]
    public string Phone { get; set; } = string.Empty;

    public int? CityId { get; set; }
}
