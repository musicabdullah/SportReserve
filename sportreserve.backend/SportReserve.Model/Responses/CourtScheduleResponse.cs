namespace SportReserve.Model.Responses;

public record CourtScheduleResponse(
    int Id,
    int CourtId,
    DayOfWeek DayOfWeek,
    TimeOnly StartTime,
    TimeOnly EndTime);
