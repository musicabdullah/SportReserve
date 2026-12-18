namespace SportReserve.Services.Database.Entities;

public class ReservationStatus : ReferenceEntity
{
    // Imaju ga samo sistemski statusi (ReservationStatusCodes). Statusi koje doda administrator nemaju kod.
    public string? Code { get; set; }
    public string? Description { get; set; }
    public string Color { get; set; } = string.Empty;
    public bool CountsTowardsValue { get; set; }
    public bool IsSystem { get; set; }
}
