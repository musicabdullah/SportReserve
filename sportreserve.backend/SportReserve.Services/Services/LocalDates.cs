namespace SportReserve.Services.Services;

// Filteri po lokalnom datumu se porede s vremenima u UTC.
internal static class LocalDates
{
    // Lokalna ponoć u ovoj zoni uvijek postoji (prelaz na ljetno i zimsko vrijeme je u 02:00 i 03:00).
    public static DateTime StartOfDayUtc(DateOnly date, TimeZoneInfo timeZone) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(TimeOnly.MinValue), timeZone);
}
