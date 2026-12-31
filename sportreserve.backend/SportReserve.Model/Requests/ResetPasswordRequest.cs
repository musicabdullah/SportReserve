using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.Requests;

public class ResetPasswordRequest
{
    [Required(ErrorMessage = "Email je obavezan.")]
    [StringLength(256, ErrorMessage = "Email može imati najviše 256 znakova.")]
    [RegularExpression(AccountRules.EmailPattern, ErrorMessage = AccountRules.EmailMessage)]
    public string Email { get; set; } = string.Empty;

    [Required(ErrorMessage = "Kod je obavezan.")]
    [RegularExpression(PasswordResetRules.CodePattern, ErrorMessage = PasswordResetRules.CodeMessage)]
    public string Code { get; set; } = string.Empty;

    [Required(ErrorMessage = "Nova lozinka je obavezna.")]
    [RegularExpression(AccountRules.PasswordPattern, ErrorMessage = AccountRules.PasswordMessage)]
    public string NewPassword { get; set; } = string.Empty;

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(NewPassword), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string ConfirmPassword { get; set; } = string.Empty;
}
