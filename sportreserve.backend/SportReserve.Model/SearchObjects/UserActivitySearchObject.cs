using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.SearchObjects;

// Period je po lokalnom datumu događaja, obje granice uključene.
public class UserActivitySearchObject : BaseSearchObject, IValidatableObject
{
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext) =>
        DateRangeRules.Validate(DateFrom, DateTo);
}
