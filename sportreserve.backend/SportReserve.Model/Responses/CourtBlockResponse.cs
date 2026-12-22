namespace SportReserve.Model.Responses;

public record CourtBlockResponse(
    int Id,
    int CourtId,
    string CourtName,
    int SportsFacilityId,
    string SportsFacilityName,
    DateOnly Date,
    TimeOnly StartTime,
    TimeOnly EndTime,
    int BlockReasonId,
    string BlockReasonName,
    string? Note);
