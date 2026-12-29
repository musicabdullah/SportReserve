using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.SearchObjects;

// Period je po lokalnom datumu početka termina, obje granice uključene. Bez datuma važi tekući mjesec.
public class DashboardSearchObject : IValidatableObject
{
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (DateFrom.HasValue != DateTo.HasValue)
        {
            yield return new ValidationResult("Datum od i datum do se zadaju zajedno.", [nameof(DateTo)]);
        }
        else if (DateFrom is { } from && DateTo is { } to)
        {
            if (to < from)
            {
                yield return new ValidationResult("Datum \"do\" ne može biti prije datuma \"od\".", [nameof(DateTo)]);
            }
            else if (to.DayNumber - from.DayNumber >= DashboardRules.MaxPeriodDays)
            {
                yield return new ValidationResult(
                    $"Period može imati najviše {DashboardRules.MaxPeriodDays} dana.", [nameof(DateTo)]);
            }
            else if (to == DateOnly.MaxValue)
            {
                // Kraj perioda je početak narednog dana, a on poslije najvećeg datuma ne postoji.
                yield return new ValidationResult("Datum nije ispravan.", [nameof(DateTo)]);
            }
        }
    }
}
