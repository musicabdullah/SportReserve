namespace SportReserve.Services.Database.Entities;

public class SportsFacility : BaseEntity
{
    public string Name { get; set; } = string.Empty;
    public string Address { get; set; } = string.Empty;
    public string? Description { get; set; }
    public string Phone { get; set; } = string.Empty;

    // Informativan tekst za korisnika. Termini se računaju samo iz rasporeda terena (CourtSchedule).
    public string WorkingHours { get; set; } = string.Empty;
    public bool IsActive { get; set; } = true;

    public int CityId { get; set; }
    public City City { get; set; } = null!;

    public ICollection<Court> Courts { get; set; } = [];
}
