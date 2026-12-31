using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Datum i vrijeme su lokalno vrijeme objekta.
public class CourtBlockRequest : IValidatableObject
{
    [Range(1, int.MaxValue, ErrorMessage = "Teren je obavezan.")]
    public int CourtId { get; set; }

    [Required(ErrorMessage = "Datum je obavezan.")]
    public DateOnly? Date { get; set; }

    [Required(ErrorMessage = "Vrijeme početka je obavezno.")]
    public TimeOnly? StartTime { get; set; }

    [Required(ErrorMessage = "Vrijeme kraja je obavezno.")]
    public TimeOnly? EndTime { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Razlog blokade je obavezan.")]
    public int BlockReasonId { get; set; }

    [StringLength(500, ErrorMessage = "Napomena može imati najviše 500 znakova.")]
    public string? Note { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext) =>
        TimeRangeRules.Validate(StartTime, EndTime);
}
