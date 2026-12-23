namespace SportReserve.Model.SearchObjects;

// Period je po lokalnom datumu događaja, obje granice uključene.
public class UserActivitySearchObject : BaseSearchObject
{
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }
}
