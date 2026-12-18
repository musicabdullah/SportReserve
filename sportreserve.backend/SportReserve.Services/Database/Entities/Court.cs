namespace SportReserve.Services.Database.Entities;

public class Court : BaseEntity
{
    public string Name { get; set; } = string.Empty;
    public int Capacity { get; set; }
    public int SlotDurationMinutes { get; set; }
    public decimal Price { get; set; }
    public bool IsActive { get; set; } = true;

    public int SportsFacilityId { get; set; }
    public SportsFacility SportsFacility { get; set; } = null!;
    public int SportId { get; set; }
    public Sport Sport { get; set; } = null!;
    public int SurfaceTypeId { get; set; }
    public SurfaceType SurfaceType { get; set; } = null!;
    public int CourtTypeId { get; set; }
    public CourtType CourtType { get; set; } = null!;

    public ICollection<CourtSchedule> Schedules { get; set; } = [];
    public ICollection<CourtBlock> Blocks { get; set; } = [];
}
