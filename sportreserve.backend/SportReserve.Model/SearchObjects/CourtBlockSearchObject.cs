using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.SearchObjects;

// Period je po lokalnom datumu blokade, obje granice uključene.
public class CourtBlockSearchObject : BaseSearchObject, IValidatableObject
{
    public int? SportsFacilityId { get; set; }
    public int? CourtId { get; set; }
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext) =>
        DateRangeRules.Validate(DateFrom, DateTo);
}
