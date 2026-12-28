using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.Requests;

public class ChangePasswordRequest
{
    // Format se ne provjerava, kao ni pri prijavi: postojeća lozinka može biti starija od pravila.
    [Required(ErrorMessage = "Trenutna lozinka je obavezna.")]
    [StringLength(100, ErrorMessage = "Trenutna lozinka može imati najviše 100 znakova.")]
    public string CurrentPassword { get; set; } = string.Empty;

    [Required(ErrorMessage = "Nova lozinka je obavezna.")]
    [RegularExpression(AccountRules.PasswordPattern, ErrorMessage = AccountRules.PasswordMessage)]
    public string NewPassword { get; set; } = string.Empty;

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(NewPassword), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string ConfirmPassword { get; set; } = string.Empty;
}
