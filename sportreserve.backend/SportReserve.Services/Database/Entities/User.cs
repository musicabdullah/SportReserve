namespace SportReserve.Services.Database.Entities;

public class User : BaseEntity
{
    public string FirstName { get; set; } = string.Empty;
    public string LastName { get; set; } = string.Empty;
    public string Username { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string Phone { get; set; } = string.Empty;
    public string PasswordHash { get; set; } = string.Empty;
    public string PasswordSalt { get; set; } = string.Empty;
    public bool IsActive { get; set; } = true;
    public byte[]? ProfileImage { get; set; }
    public string? ProfileImageContentType { get; set; }

    public int RoleId { get; set; }
    public Role Role { get; set; } = null!;
    public int? CityId { get; set; }
    public City? City { get; set; }
}
