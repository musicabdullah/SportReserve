namespace SportReserve.Model.Constants;

// Težine i granice su opisane u docs/recommender-dokumentacija.md i mijenjaju se zajedno s njom.
public static class RecommendationRules
{
    public const int DefaultTake = 5;
    public const int MaxTake = 10;
    public const int MaxReasons = 2;

    // Pregledi i popularnost gledaju samo ovoliko dana unazad.
    public const int PeriodDays = 30;

    public const decimal SportWeight = 0.35m;
    public const decimal CityWeight = 0.25m;
    public const decimal ViewsWeight = 0.15m;
    public const decimal PopularityWeight = 0.15m;
    public const decimal PriceWeight = 0.10m;
    public const decimal FamiliarityPenalty = 0.30m;

    // Dio prosječne cijene na kojem signal cijene padne na 0.
    public const decimal PriceTolerance = 0.30m;

    public const int ViewsForFullSignal = 5;
    public const int ReservationsForFullPenalty = 5;
}
