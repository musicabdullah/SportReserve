using SportReserve.Model.Enums;

namespace SportReserve.Services.Database.Entities;

// Vrijeme promjene je CreatedAt. Zapisi se samo dodaju.
public class ReservationStatusHistory : BaseEntity
{
    public StatusChangeActor Actor { get; set; }
    public string? Note { get; set; }

    public int ReservationId { get; set; }
    public Reservation Reservation { get; set; } = null!;

    // Prazan je samo za prvi zapis, kad rezervacija nastaje.
    public int? OldStatusId { get; set; }
    public ReservationStatus? OldStatus { get; set; }
    public int NewStatusId { get; set; }
    public ReservationStatus NewStatus { get; set; } = null!;

    // Prazan je kad promjenu izvrši sistem.
    public int? ChangedByUserId { get; set; }
    public User? ChangedByUser { get; set; }
    public int? CancellationReasonId { get; set; }
    public CancellationReason? CancellationReason { get; set; }
}
