namespace SportReserve.Services.Database.Entities;

public class PasswordResetCode : BaseEntity
{
    public string CodeHash { get; set; } = string.Empty;
    public string CodeSalt { get; set; } = string.Empty;
    public DateTime ExpiresUtc { get; set; }
    public int FailedAttempts { get; set; }

    // Postavlja se kad je kod iskorišten ili zamijenjen novim.
    public DateTime? InvalidatedAt { get; set; }

    public int UserId { get; set; }
    public User User { get; set; } = null!;
}
