namespace SportReserve.Services.Database.Entities;

public class RevokedToken : BaseEntity
{
    public Guid Jti { get; set; }
    public DateTime ExpiresUtc { get; set; }

    public int UserId { get; set; }
    public User User { get; set; } = null!;
}
