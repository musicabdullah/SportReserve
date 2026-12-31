using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.SearchObjects;

// Period je po lokalnom datumu početka termina, obje granice uključene. Bez datuma važi tekući mjesec.
public class PeriodSearchObject : IValidatableObject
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
            // Obrnut period ima negativnu dužinu, pa ide na zajednička pravila.
            if (to.DayNumber - from.DayNumber >= PeriodRules.MaxPeriodDays)
            {
                yield return new ValidationResult(
                    $"Period može imati najviše {PeriodRules.MaxPeriodDays} dana.", [nameof(DateTo)]);
                yield break;
            }

            foreach (var error in DateRangeRules.Validate(from, to))
            {
                yield return error;
            }
        }
    }
}
