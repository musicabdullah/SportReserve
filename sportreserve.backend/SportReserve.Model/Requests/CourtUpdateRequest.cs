using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Bez objekta: teren se ne premješta u drugi objekat, jer bi njegove rezervacije i raspored prešli s njim.
public class CourtUpdateRequest : IValidatableObject
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [StringLength(100, ErrorMessage = "Naziv može imati najviše 100 znakova.")]
    public string Name { get; set; } = string.Empty;

    [Range(1, int.MaxValue, ErrorMessage = "Sport je obavezan.")]
    public int SportId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Vrsta podloge je obavezna.")]
    public int SurfaceTypeId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Tip terena je obavezan.")]
    public int CourtTypeId { get; set; }

    [Range(1, 500, ErrorMessage = "Kapacitet mora biti između 1 i 500.")]
    public int Capacity { get; set; }

    [AllowedValues(30, 60, 90, ErrorMessage = "Trajanje termina mora biti 30, 60 ili 90 minuta.")]
    public int SlotDurationMinutes { get; set; }

    [Range(typeof(decimal), "0", "1000", ErrorMessage = "Cijena termina mora biti između 0,00 i 1.000,00 KM.")]
    public decimal Price { get; set; }

    public bool IsActive { get; set; } = true;

    // Kolona je decimal(10,2): treća decimala bi se u bazi tiho zaokružila.
    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (decimal.Round(Price, 2) != Price)
        {
            yield return new ValidationResult("Cijena termina može imati najviše 2 decimale.", [nameof(Price)]);
        }
    }
}
