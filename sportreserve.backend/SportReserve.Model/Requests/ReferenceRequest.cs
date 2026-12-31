using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Zajednička polja svih šifarnika. Šifarnik koji ima samo naziv i status koristi ovu klasu direktno.
public class ReferenceRequest
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [StringLength(100, ErrorMessage = "Naziv može imati najviše 100 znakova.")]
    public string Name { get; set; } = string.Empty;

    public bool IsActive { get; set; } = true;
}
