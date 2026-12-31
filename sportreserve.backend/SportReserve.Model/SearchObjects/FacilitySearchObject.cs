namespace SportReserve.Model.SearchObjects;

// Fts traži po nazivu i adresi.
public class FacilitySearchObject : BaseSearchObject
{
    public int? CityId { get; set; }
    public int? SportId { get; set; }
    public bool? IsActive { get; set; }
}
