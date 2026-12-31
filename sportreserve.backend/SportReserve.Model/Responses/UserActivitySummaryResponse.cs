namespace SportReserve.Model.Responses;

public record UserActivitySummaryResponse(int CompletedCount, int CancelledCount, string? TopSportName);
