namespace SportReserve.Services.Database.Entities;

// Korisnik je otvorio detalje objekta (vrijeme je CreatedAt). Signal za preporuke.
public class FacilityView : BaseEntity
{
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public int SportsFacilityId { get; set; }
    public SportsFacility SportsFacility { get; set; } = null!;
}
