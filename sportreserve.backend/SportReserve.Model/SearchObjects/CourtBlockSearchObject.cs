namespace SportReserve.Model.SearchObjects;

// Period je po lokalnom datumu blokade, obje granice uključene.
public class CourtBlockSearchObject : BaseSearchObject
{
    public int? SportsFacilityId { get; set; }
    public int? CourtId { get; set; }
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }
}
