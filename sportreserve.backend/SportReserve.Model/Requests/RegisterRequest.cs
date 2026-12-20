using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class RegisterRequest
{
    [Required(ErrorMessage = "Ime je obavezno.")]
    [StringLength(50, ErrorMessage = "Ime može imati najviše 50 znakova.")]
    public string FirstName { get; set; } = string.Empty;

    [Required(ErrorMessage = "Prezime je obavezno.")]
    [StringLength(50, ErrorMessage = "Prezime može imati najviše 50 znakova.")]
    public string LastName { get; set; } = string.Empty;

    // Bez znaka @, da se korisničko ime pri prijavi ne može poklopiti s tuđim emailom.
    [Required(ErrorMessage = "Korisničko ime je obavezno.")]
    [RegularExpression("^[A-Za-z0-9._-]{3,50}$",
        ErrorMessage = "Korisničko ime mora imati 3 do 50 znakova: slova (a–z), brojevi, tačka, crtica ili donja crta.")]
    public string Username { get; set; } = string.Empty;

    [Required(ErrorMessage = "Email je obavezan.")]
    [StringLength(256, ErrorMessage = "Email može imati najviše 256 znakova.")]
    [RegularExpression(@"^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$", ErrorMessage = "Email mora biti u formatu ime@domena.ba.")]
    public string Email { get; set; } = string.Empty;

    [Required(ErrorMessage = "Telefon je obavezan.")]
    [StringLength(20, ErrorMessage = "Telefon može imati najviše 20 znakova.")]
    [RegularExpression(@"^\+?[0-9](?: ?[0-9]){7,14}$",
        ErrorMessage = "Telefon mora imati 8 do 15 cifara, npr. 061 123 456 ili +387 61 123 456.")]
    public string Phone { get; set; } = string.Empty;

    [Required(ErrorMessage = "Lozinka je obavezna.")]
    [RegularExpression(@"^(?=.*\p{L})(?=.*[0-9]).{8,100}$",
        ErrorMessage = "Lozinka mora imati 8 do 100 znakova, bar jedno slovo i bar jedan broj.")]
    public string Password { get; set; } = string.Empty;

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(Password), ErrorMessage = "Lozinke se ne podudaraju.")]
    public string ConfirmPassword { get; set; } = string.Empty;
}
