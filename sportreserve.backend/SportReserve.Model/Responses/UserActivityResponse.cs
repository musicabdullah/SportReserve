namespace SportReserve.Model.Responses;

// Sažetak važi za cijeli izabrani period, ne samo za stranicu.
public record UserActivityResponse(PagedResult<UserActivityItemResponse> Activities, UserActivitySummaryResponse Summary);
