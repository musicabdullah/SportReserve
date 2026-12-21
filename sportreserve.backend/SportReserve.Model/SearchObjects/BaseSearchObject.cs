using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.SearchObjects;

public class BaseSearchObject
{
    // Vrijednost van granica se ograničava umjesto da se odbije, pa lista nikad nema više od MaxPageSize stavki.
    public int Page
    {
        get;
        set => field = Math.Clamp(value, 1, PagingRules.MaxPage);
    } = 1;

    public int PageSize
    {
        get;
        set => field = Math.Clamp(value, 1, PagingRules.MaxPageSize);
    } = PagingRules.DefaultPageSize;

    [StringLength(100, ErrorMessage = "Pretraga može imati najviše 100 znakova.")]
    public string? Fts { get; set; }
}
