namespace SportReserve.Model.SearchObjects;

public class CourtSearchObject : BaseSearchObject
{
    public int? SportsFacilityId { get; set; }
    public int? SportId { get; set; }
    public bool? IsActive { get; set; }
}
