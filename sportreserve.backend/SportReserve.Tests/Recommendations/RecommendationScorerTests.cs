using SportReserve.Services.Recommendations;

namespace SportReserve.Tests.Recommendations;

// Testovi po signalu porede dva inače jednaka objekta. Bez signala prvi je "A" (po nazivu), a signal ga prestigne objektom "B".
public class RecommendationScorerTests
{
    private const int Mostar = 1;
    private const int Sarajevo = 2;
    private const int Fudbal = 1;
    private const int Tenis = 2;
    private const int OtherFacility = 99;

    private static readonly Dictionary<int, int> NoViews = [];

    [Fact]
    public void WithoutDifferences_OrderIsByName()
    {
        var ranked = RecommendationScorer.Rank(User(), [Facility(2, "B"), Facility(1, "A")]);

        Assert.Equal([1, 2], ranked.Select(facility => facility.FacilityId));
        Assert.Equal(ranked[0].Score, ranked[1].Score);
    }

    [Fact]
    public void Sport_ChangesScoreAndOrder()
    {
        // Sve rezervacije su tenis u drugom gradu; cijena je preko tolerancije, pa samo sport pravi razliku.
        var user = User(reservations: [Reservation(OtherFacility, city: 3, Tenis, count: 4, price: 500)]);

        var ranked = RecommendationScorer.Rank(user, [Facility(1, "A", sport: Fudbal), Facility(2, "B", sport: Tenis)]);

        AssertOrder(ranked, (2, 0.60m), (1, 0.25m));
        Assert.Equal("Igraš: Tenis", ranked[0].Reasons[0]);
    }

    [Fact]
    public void Sport_WithTwoCourts_IsCountedOnce()
    {
        // Polovina rezervacija je tenis, pa bi dvaput brojan sport dao 0,60 umjesto 0,425.
        var user = User(reservations:
        [
            Reservation(OtherFacility, city: 3, Tenis, count: 2, price: 500),
            Reservation(OtherFacility, city: 3, sport: 3, count: 2, price: 500),
        ]);
        var oneCourt = Facility(1, "A", sport: Tenis);
        var twoCourts = oneCourt with { Id = 2, Name = "B", Courts = [oneCourt.Courts[0], oneCourt.Courts[0]] };

        var ranked = RecommendationScorer.Rank(user, [oneCourt, twoCourts]);

        AssertOrder(ranked, (1, 0.425m), (2, 0.425m));
    }

    [Fact]
    public void City_FromProfile_ChangesScoreAndOrder()
    {
        var ranked = RecommendationScorer.Rank(
            User(city: Sarajevo), [Facility(1, "A", recent: 1), Facility(2, "B", city: Sarajevo, recent: 1)]);

        AssertOrder(ranked, (2, 0.40m), (1, 0.15m));
        Assert.Equal("U tvom gradu: Sarajevo", ranked[0].Reasons[0]);
    }

    [Fact]
    public void City_FromReservations_CountsAsShare()
    {
        var user = User(city: null, reservations:
        [
            Reservation(OtherFacility, Sarajevo, sport: 3, count: 3, price: 500),
            Reservation(OtherFacility, city: 3, sport: 3, count: 1, price: 500),
        ]);

        var ranked = RecommendationScorer.Rank(
            user, [Facility(1, "A", recent: 1), Facility(2, "B", city: Sarajevo, recent: 1)]);

        AssertOrder(ranked, (2, 0.3375m), (1, 0.15m));
        Assert.Equal("Tvoje rezervacije u gradu: Sarajevo", ranked[0].Reasons[0]);
    }

    [Theory]
    [InlineData(1, 0.28)]
    [InlineData(5, 0.40)]
    [InlineData(20, 0.40)]
    public void Views_ChangeScoreAndOrder_UpToFive(int views, double score)
    {
        var user = User(views: new Dictionary<int, int> { [2] = views });

        var ranked = RecommendationScorer.Rank(user, [Facility(1, "A"), Facility(2, "B")]);

        AssertOrder(ranked, (2, (decimal)score), (1, 0.25m));
        Assert.Contains("Nedavno pregledano", ranked[0].Reasons);
    }

    [Fact]
    public void Popularity_ChangesScoreAndOrder()
    {
        var ranked = RecommendationScorer.Rank(User(), [Facility(1, "A", recent: 4), Facility(2, "B", recent: 10)]);

        AssertOrder(ranked, (2, 0.40m), (1, 0.31m));
        Assert.Contains("Rezervacija u zadnjih 30 dana: 10", ranked[0].Reasons);
    }

    [Theory]
    [InlineData(100, 0.35)]
    [InlineData(115, 0.30)]
    [InlineData(85, 0.30)]
    public void Price_ChangesScoreAndOrder(int price, double score)
    {
        // Prosjek je 100 KM, pa signal padne na 0 na 70 i na 130 KM.
        var user = User(reservations: [Reservation(OtherFacility, city: 3, sport: 3, count: 2, price: 100)]);

        var ranked = RecommendationScorer.Rank(user, [Facility(1, "A", price: 130), Facility(2, "B", price: price)]);

        AssertOrder(ranked, (2, (decimal)score), (1, 0.25m));
        Assert.Contains("Cijena blizu tvog prosjeka", ranked[0].Reasons);
    }

    [Fact]
    public void Price_WhenAverageIsZero_MatchesOnlyFreeCourt()
    {
        var user = User(reservations: [Reservation(OtherFacility, city: 3, sport: 3, count: 2, price: 0)]);

        var ranked = RecommendationScorer.Rank(user, [Facility(1, "A", price: 10), Facility(2, "B", price: 0)]);

        AssertOrder(ranked, (2, 0.35m), (1, 0.25m));
    }

    [Theory]
    [InlineData(1, 0.54)]
    [InlineData(5, 0.30)]
    [InlineData(20, 0.30)]
    public void Familiarity_LowersScoreAndOrder_UpToFive(int count, double score)
    {
        var user = User(reservations: [Reservation(1, Mostar, Fudbal, count, price: 500)]);

        var ranked = RecommendationScorer.Rank(user, [Facility(1, "A"), Facility(2, "B")]);

        AssertOrder(ranked, (2, 0.60m), (1, (decimal)score));
    }

    [Fact]
    public void ColdStart_UsesProfileCity_ThenPopularity()
    {
        FacilityCandidate[] candidates =
        [
            Facility(1, "A", city: Sarajevo, recent: 10),
            Facility(2, "B", recent: 2),
            Facility(3, "C", recent: 4),
            Facility(4, "D", city: Sarajevo, recent: 0),
        ];

        var withCity = RecommendationScorer.Rank(User(), candidates);
        var withoutCity = RecommendationScorer.Rank(User(city: null), candidates);

        Assert.Equal([3, 2, 1], withCity.Select(facility => facility.FacilityId));
        Assert.Equal(["U tvom gradu: Mostar", "Rezervacija u zadnjih 30 dana: 4"], withCity[0].Reasons);
        Assert.Equal([1, 3, 2], withoutCity.Select(facility => facility.FacilityId));
        Assert.All(withoutCity, facility => Assert.StartsWith("Rezervacija u zadnjih 30 dana", Assert.Single(facility.Reasons)));
    }

    [Fact]
    public void WithoutAnySignal_NothingIsRecommended()
    {
        Assert.Empty(RecommendationScorer.Rank(User(city: null), [Facility(1, "A")]));
        Assert.Empty(RecommendationScorer.Rank(User(), []));
    }

    // Brojevi su iz odjeljka "Primjer računa" u docs/recommender-dokumentacija.md.
    [Fact]
    public void DocumentationExample_GivesTheSameScores()
    {
        const int scMost = 1;
        const int teniskiPark = 2;
        const int dvoranaVrelo = 3;
        var user = User(
            reservations: [Reservation(scMost, Mostar, Fudbal, 6, 40), Reservation(dvoranaVrelo, Sarajevo, Tenis, 4, 40)],
            views: new Dictionary<int, int> { [scMost] = 5, [teniskiPark] = 2 });
        FacilityCandidate[] candidates =
        [
            Facility(scMost, "SC Most", sport: Fudbal, price: 40, recent: 8),
            Facility(teniskiPark, "Teniski park", sport: Tenis, price: 34, recent: 5),
            new(dvoranaVrelo, "Dvorana Vrelo", Sarajevo, "Sarajevo",
                [new CandidateCourt(Fudbal, "Mali fudbal", 60), new CandidateCourt(Tenis, "Tenis", 46)], 10),
        ];

        var ranked = RecommendationScorer.Rank(user, candidates);

        AssertOrder(ranked, (teniskiPark, 0.575m), (scMost, 0.530m), (dvoranaVrelo, 0.410m));
        Assert.Equal(["U tvom gradu: Mostar", "Igraš: Tenis"], ranked[0].Reasons);
        Assert.Equal(["Igraš: Mali fudbal", "Rezervacija u zadnjih 30 dana: 10"], ranked[2].Reasons);
    }

    private static UserSignals User(
        int? city = Mostar, ReservationSignal[]? reservations = null, Dictionary<int, int>? views = null) =>
        new(city, reservations ?? [], views ?? NoViews);

    private static ReservationSignal Reservation(int facility, int city, int sport, int count, decimal price) =>
        new(facility, city, sport, count, count * price);

    private static FacilityCandidate Facility(
        int id, string name, int city = Mostar, int sport = Fudbal, decimal price = 40, int recent = 0) =>
        new(
            id, name, city, city == Mostar ? "Mostar" : "Sarajevo",
            [new CandidateCourt(sport, sport == Fudbal ? "Mali fudbal" : "Tenis", price)], recent);

    private static void AssertOrder(IReadOnlyList<ScoredFacility> ranked, params (int Id, decimal Score)[] expected) =>
        Assert.Equal(expected, ranked.Select(facility => (facility.FacilityId, facility.Score)));
}
