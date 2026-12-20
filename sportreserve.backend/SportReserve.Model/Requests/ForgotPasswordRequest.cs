using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.Requests;

public class ForgotPasswordRequest
{
    [Required(ErrorMessage = "Email je obavezan.")]
    [StringLength(256, ErrorMessage = "Email može imati najviše 256 znakova.")]
    [RegularExpression(AccountRules.EmailPattern, ErrorMessage = AccountRules.EmailMessage)]
    public string Email { get; set; } = string.Empty;
}
