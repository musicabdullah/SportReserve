using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.SearchObjects;

// Zajednička pravila za filter "od–do". Granice nisu obavezne; ko traži oba datuma, to provjerava sam.
internal static class DateRangeRules
{
    public static IEnumerable<ValidationResult> Validate(DateOnly? dateFrom, DateOnly? dateTo)
    {
        if (dateTo < dateFrom)
        {
            yield return new ValidationResult("Datum \"do\" ne može biti prije datuma \"od\".", ["DateTo"]);
        }
        else if (dateTo == DateOnly.MaxValue)
        {
            // Kraj perioda je početak narednog dana, a on poslije najvećeg datuma ne postoji.
            yield return new ValidationResult("Datum nije ispravan.", ["DateTo"]);
        }
    }
}
