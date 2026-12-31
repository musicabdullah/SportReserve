namespace SportReserve.Services.Database.Entities;

// Interval rada terena za dan u sedmici. Vrijeme je lokalno vrijeme objekta, ne UTC.
public class CourtSchedule : BaseEntity
{
    public DayOfWeek DayOfWeek { get; set; }
    public TimeOnly StartTime { get; set; }
    public TimeOnly EndTime { get; set; }

    public int CourtId { get; set; }
    public Court Court { get; set; } = null!;
}
