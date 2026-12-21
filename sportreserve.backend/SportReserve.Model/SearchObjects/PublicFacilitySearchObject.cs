using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Enums;

namespace SportReserve.Model.SearchObjects;

// Sport i najviša cijena važe za isti teren: objekat mora imati aktivan teren tog sporta do te cijene.
public class PublicFacilitySearchObject : BaseSearchObject
{
    public int? CityId { get; set; }
    public int? SportId { get; set; }

    [Range(typeof(decimal), "0", "1000", ErrorMessage = "Najviša cijena mora biti između 0,00 i 1.000,00 KM.")]
    public decimal? MaxPrice { get; set; }

    public FacilitySortBy SortBy { get; set; } = FacilitySortBy.Name;
}
