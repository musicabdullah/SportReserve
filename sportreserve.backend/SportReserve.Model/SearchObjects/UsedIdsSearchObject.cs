using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.SearchObjects;

// Zapisi jedne stranice liste, pa ih nema više nego što stranica smije imati.
public class UsedIdsSearchObject
{
    [MinLength(1, ErrorMessage = "Navedite bar jedan zapis.")]
    [MaxLength(PagingRules.MaxPageSize, ErrorMessage = "Odjednom se može provjeriti najviše 100 zapisa.")]
    public int[] Ids { get; set; } = [];
}
