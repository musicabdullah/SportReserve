namespace SportReserve.Model.SearchObjects;

// Grad je grad objekta u kojem je teren. Bez njega izvještaj obuhvata sve gradove.
public class ReportSearchObject : PeriodSearchObject
{
    public int? CityId { get; set; }
}
