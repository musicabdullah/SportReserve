using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Enums;

namespace SportReserve.Model.Requests;

// Pravila formata iz registracije se ovdje ne provjeravaju: pogrešan unos dobija istu neutralnu poruku kao pogrešna lozinka.
public class LoginRequest
{
    [Required(ErrorMessage = "Email ili korisničko ime je obavezno.")]
    [StringLength(256, ErrorMessage = "Email ili korisničko ime može imati najviše 256 znakova.")]
    public string UsernameOrEmail { get; set; } = string.Empty;

    [Required(ErrorMessage = "Lozinka je obavezna.")]
    [StringLength(100, ErrorMessage = "Lozinka može imati najviše 100 znakova.")]
    public string Password { get; set; } = string.Empty;

    [Required(ErrorMessage = "Aplikacija je obavezna.")]
    // JSON konverter prihvata i "Mobile, Desktop", što nije nijedna od dvije aplikacije.
    [EnumDataType(typeof(ClientApp), ErrorMessage = "Vrijednost nije ispravna.")]
    public ClientApp? ClientApp { get; set; }
}
