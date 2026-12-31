namespace SportReserve.Services.Services;

internal static class Percentages
{
    public static decimal Of(decimal part, decimal total) =>
        total == 0 ? 0 : Math.Round(100m * part / total, 1, MidpointRounding.AwayFromZero);
}
