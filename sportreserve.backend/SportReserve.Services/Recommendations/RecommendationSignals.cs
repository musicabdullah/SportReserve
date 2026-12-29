namespace SportReserve.Services.Recommendations;

// Podaci iz kojih se računa skor; RecommendationService ih čita iz baze.
public sealed record UserSignals(
    int? CityId,
    IReadOnlyList<ReservationSignal> Reservations,
    IReadOnlyDictionary<int, int> ViewsByFacility);

// Korisnikove rezervacije jednog sporta u jednom objektu.
public sealed record ReservationSignal(int FacilityId, int CityId, int SportId, int Count, decimal TotalPrice);

public sealed record FacilityCandidate(
    int Id,
    string Name,
    int CityId,
    string CityName,
    IReadOnlyList<CandidateCourt> Courts,
    int RecentReservationCount);

public sealed record CandidateCourt(int SportId, string SportName, decimal Price);

public sealed record ScoredFacility(int FacilityId, decimal Score, IReadOnlyList<string> Reasons);
