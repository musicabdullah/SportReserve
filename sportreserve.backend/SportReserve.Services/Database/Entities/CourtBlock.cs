namespace SportReserve.Services.Database.Entities;

// Datum i vrijeme su lokalno vrijeme objekta, ne UTC.
public class CourtBlock : BaseEntity
{
    public DateOnly Date { get; set; }
    public TimeOnly StartTime { get; set; }
    public TimeOnly EndTime { get; set; }
    public string? Note { get; set; }

    public int CourtId { get; set; }
    public Court Court { get; set; } = null!;
    public int BlockReasonId { get; set; }
    public BlockReason BlockReason { get; set; } = null!;
}
