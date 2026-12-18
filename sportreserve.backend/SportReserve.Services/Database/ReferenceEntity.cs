namespace SportReserve.Services.Database;

// Zajednička polja svih šifarnika.
public abstract class ReferenceEntity : BaseEntity
{
    public string Name { get; set; } = string.Empty;
    public bool IsActive { get; set; } = true;
}
