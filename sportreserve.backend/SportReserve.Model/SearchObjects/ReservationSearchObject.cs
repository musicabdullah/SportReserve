using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.SearchObjects;

// Fts traži po imenu, prezimenu i emailu korisnika, a UserId daje historiju jednog korisnika. Period je po lokalnom datumu početka, obje granice uključene.
// Bez statusa lista ima samo potvrđene rezervacije; filter statusa pokazuje i one koje nikad nisu potvrđene.
public class ReservationSearchObject : BaseSearchObject, IValidatableObject
{
    public int? UserId { get; set; }
    public int? SportsFacilityId { get; set; }
    public int? CourtId { get; set; }
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }
    public int? ReservationStatusId { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext) =>
        DateRangeRules.Validate(DateFrom, DateTo);
}
