using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

// Filteri po lokalnom datumu se porede s vremenima u UTC.
internal static class LocalDates
{
    // Lokalna ponoć u ovoj zoni uvijek postoji (prelaz na ljetno i zimsko vrijeme je u 02:00 i 03:00).
    public static DateTime StartOfDayUtc(DateOnly date, TimeZoneInfo timeZone) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(TimeOnly.MinValue), timeZone);

    // Bez datuma važi tekući mjesec. ToUtc je početak dana poslije perioda, pa se poredi sa "manje od".
    public static (DateOnly From, DateOnly To, DateTime FromUtc, DateTime ToUtc) GetPeriod(
        PeriodSearchObject search, TimeZoneInfo timeZone)
    {
        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, timeZone));
        var firstDay = new DateOnly(today.Year, today.Month, 1);
        var from = search.DateFrom ?? firstDay;
        var to = search.DateTo ?? firstDay.AddMonths(1).AddDays(-1);
        return (from, to, StartOfDayUtc(from, timeZone), StartOfDayUtc(to.AddDays(1), timeZone));
    }
}
