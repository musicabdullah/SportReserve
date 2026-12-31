using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Vrijeme je lokalno vrijeme objekta.
public class CourtScheduleRequest : IValidatableObject
{
    [Range(1, int.MaxValue, ErrorMessage = "Teren je obavezan.")]
    public int CourtId { get; set; }

    [Required(ErrorMessage = "Dan u sedmici je obavezan.")]
    [EnumDataType(typeof(DayOfWeek), ErrorMessage = "Dan u sedmici nije ispravan.")]
    public DayOfWeek? DayOfWeek { get; set; }

    [Required(ErrorMessage = "Vrijeme početka je obavezno.")]
    public TimeOnly? StartTime { get; set; }

    [Required(ErrorMessage = "Vrijeme kraja je obavezno.")]
    public TimeOnly? EndTime { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext) =>
        TimeRangeRules.Validate(StartTime, EndTime);
}
