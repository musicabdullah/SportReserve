namespace SportReserve.Services.Database.Entities;

public class Reservation : BaseEntity
{
    public string ReservationNumber { get; set; } = string.Empty;
    public DateTime StartUtc { get; set; }
    public DateTime EndUtc { get; set; }

    // Kopija cijene terena iz trenutka kreiranja: kasnija promjena cijene ne mijenja rezervaciju.
    public decimal Price { get; set; }
    public string? Note { get; set; }
    public DateTime HoldExpiresUtc { get; set; }
    public DateTime? ConfirmedAt { get; set; }

    // True dok rezervacija zauzima termin (na čekanju ili potvrđena). Na njemu stoji unique indeks termina,
    // jer filter indeksa ne može čitati status iz druge tabele.
    public bool HoldsSlot { get; set; }

    // SQL Server ga mijenja pri svakoj izmjeni reda, pa se istovremena potvrda i istek ne mogu prepisati.
    public byte[] RowVersion { get; set; } = [];

    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public int CourtId { get; set; }
    public Court Court { get; set; } = null!;
    public int ReservationStatusId { get; set; }
    public ReservationStatus ReservationStatus { get; set; } = null!;

    public ICollection<ReservationStatusHistory> StatusHistory { get; set; } = [];
}
