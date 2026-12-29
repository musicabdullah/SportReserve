namespace SportReserve.Model.SearchObjects;

// Fts traži po imenu, prezimenu i emailu.
public class UserSearchObject : BaseSearchObject
{
    public int? CityId { get; set; }
    public bool? IsActive { get; set; }
}
