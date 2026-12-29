using SportReserve.Model.Constants;

namespace SportReserve.Services.Recommendations;

// Formula iz docs/recommender-dokumentacija.md. Ne čita bazu ni sat, pa se svaki signal testira zasebno.
public static class RecommendationScorer
{
    public static IReadOnlyList<ScoredFacility> Rank(UserSignals user, IReadOnlyList<FacilityCandidate> candidates)
    {
        var maxRecentReservations = candidates.Select(candidate => candidate.RecentReservationCount).DefaultIfEmpty().Max();

        // Objekat bez ijednog razloga se ne preporučuje, jer se takva preporuka ne može objasniti.
        return candidates
            .Select(candidate => (candidate.Name, Scored: Score(user, candidate, maxRecentReservations)))
            .Where(item => item.Scored.Reasons.Count > 0)
            .OrderByDescending(item => item.Scored.Score)
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .ThenBy(item => item.Scored.FacilityId)
            .Select(item => item.Scored)
            .ToList();
    }

    private static ScoredFacility Score(UserSignals user, FacilityCandidate candidate, int maxRecentReservations)
    {
        // Kod istog doprinosa razlozi ostaju u ovom redoslijedu.
        Contribution[] contributions =
        [
            Sport(user, candidate),
            City(user, candidate),
            Views(user, candidate),
            Popularity(candidate, maxRecentReservations),
            Price(user, candidate),
        ];

        var reasons = contributions
            .Where(contribution => contribution.Points > 0)
            .OrderByDescending(contribution => contribution.Points)
            .Take(RecommendationRules.MaxReasons)
            .Select(contribution => contribution.Reason)
            .ToList();

        var score = contributions.Sum(contribution => contribution.Points)
            - (RecommendationRules.FamiliarityPenalty * Familiarity(user, candidate));
        return new ScoredFacility(candidate.Id, score, reasons);
    }

    private static Contribution Sport(UserSignals user, FacilityCandidate candidate)
    {
        var played = candidate.Courts
            .DistinctBy(court => court.SportId)
            .Select(court => (court.SportName, Count: CountReservations(user, reservation => reservation.SportId == court.SportId)))
            .OrderByDescending(sport => sport.Count)
            .ThenBy(sport => sport.SportName, StringComparer.Ordinal)
            .ToList();

        return new Contribution(
            RecommendationRules.SportWeight * Share(user, played.Sum(sport => sport.Count)),
            $"Igraš: {played.Select(sport => sport.SportName).FirstOrDefault()}");
    }

    private static Contribution City(UserSignals user, FacilityCandidate candidate)
    {
        if (candidate.CityId == user.CityId)
        {
            return new Contribution(RecommendationRules.CityWeight, $"U tvom gradu: {candidate.CityName}");
        }

        var count = CountReservations(user, reservation => reservation.CityId == candidate.CityId);
        return new Contribution(
            RecommendationRules.CityWeight * Share(user, count), $"Tvoje rezervacije u gradu: {candidate.CityName}");
    }

    private static Contribution Views(UserSignals user, FacilityCandidate candidate) =>
        new(
            RecommendationRules.ViewsWeight
                * Ratio(user.ViewsByFacility.GetValueOrDefault(candidate.Id), RecommendationRules.ViewsForFullSignal),
            "Nedavno pregledano");

    private static Contribution Popularity(FacilityCandidate candidate, int maxRecentReservations) =>
        new(
            RecommendationRules.PopularityWeight * Ratio(candidate.RecentReservationCount, maxRecentReservations),
            $"Rezervacija u zadnjih {RecommendationRules.PeriodDays} dana: {candidate.RecentReservationCount}");

    private static Contribution Price(UserSignals user, FacilityCandidate candidate) =>
        new(RecommendationRules.PriceWeight * PriceSimilarity(user, candidate), "Cijena blizu tvog prosjeka");

    private static decimal PriceSimilarity(UserSignals user, FacilityCandidate candidate)
    {
        var count = CountReservations(user, _ => true);
        if (count == 0 || candidate.Courts.Count == 0)
        {
            return 0;
        }

        var average = user.Reservations.Sum(reservation => reservation.TotalPrice) / count;
        var difference = candidate.Courts.Min(court => Math.Abs(court.Price - average));
        if (average == 0)
        {
            return difference == 0 ? 1 : 0;
        }

        return Math.Max(0, 1 - (difference / (RecommendationRules.PriceTolerance * average)));
    }

    private static decimal Familiarity(UserSignals user, FacilityCandidate candidate) =>
        Ratio(
            CountReservations(user, reservation => reservation.FacilityId == candidate.Id),
            RecommendationRules.ReservationsForFullPenalty);

    private static int CountReservations(UserSignals user, Func<ReservationSignal, bool> predicate) =>
        user.Reservations.Where(predicate).Sum(reservation => reservation.Count);

    private static decimal Share(UserSignals user, int count) => Ratio(count, CountReservations(user, _ => true));

    // Vrijednost signala je uvijek od 0 do 1.
    private static decimal Ratio(int count, int full) => full == 0 ? 0 : Math.Min(1, (decimal)count / full);

    private readonly record struct Contribution(decimal Points, string Reason);
}
