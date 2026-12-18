using SportReserve.Model.Enums;

namespace SportReserve.Services.Database.Entities;

public class EmailNotification : BaseEntity
{
    // ID poruke s RabbitMQ-a. Jedinstven je, pa Worker po njemu prepoznaje već obrađenu poruku.
    public Guid MessageId { get; set; }
    public EmailType Type { get; set; }
    public EmailStatus Status { get; set; }
    public string RecipientEmail { get; set; } = string.Empty;
    public int Attempts { get; set; }
    public string? Error { get; set; }
    public DateTime? SentAt { get; set; }

    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public int? ReservationId { get; set; }
    public Reservation? Reservation { get; set; }
}
