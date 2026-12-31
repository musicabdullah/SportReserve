using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Enums;

namespace SportReserve.Model.SearchObjects;

// Mjesec je po lokalnom datumu početka termina.
public class MyReservationSearchObject : BaseSearchObject, IValidatableObject
{
    [EnumDataType(typeof(MyReservationTab), ErrorMessage = "Kartica mora biti All, Upcoming, Completed ili Cancelled.")]
    public MyReservationTab Tab { get; set; } = MyReservationTab.All;

    [Range(2000, 2100, ErrorMessage = "Godina mora biti između 2000 i 2100.")]
    public int? Year { get; set; }

    [Range(1, 12, ErrorMessage = "Mjesec mora biti između 1 i 12.")]
    public int? Month { get; set; }

    public int? SportId { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (Year.HasValue != Month.HasValue)
        {
            yield return new ValidationResult("Mjesec i godina se zadaju zajedno.", [nameof(Month)]);
        }
    }
}
