namespace SportReserve.Model.Responses;

public record RecommendationResponse(PublicFacilityResponse Facility, IReadOnlyList<string> Reasons);
