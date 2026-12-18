using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class ReservationStatusHistoryConfiguration : IEntityTypeConfiguration<ReservationStatusHistory>
{
    public void Configure(EntityTypeBuilder<ReservationStatusHistory> builder)
    {
        builder.Property(history => history.Note).HasMaxLength(500);

        builder.HasOne(history => history.Reservation).WithMany(reservation => reservation.StatusHistory)
            .HasForeignKey(history => history.ReservationId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(history => history.OldStatus).WithMany()
            .HasForeignKey(history => history.OldStatusId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(history => history.NewStatus).WithMany()
            .HasForeignKey(history => history.NewStatusId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(history => history.ChangedByUser).WithMany()
            .HasForeignKey(history => history.ChangedByUserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(history => history.CancellationReason).WithMany()
            .HasForeignKey(history => history.CancellationReasonId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table =>
        {
            table.HasCheckConstraint("CK_ReservationStatusHistory_Actor", "[Actor] BETWEEN 1 AND 3");

            // Korisnik (1) i administrator (2) moraju biti navedeni, a sistem (3) nema korisnika.
            table.HasCheckConstraint(
                "CK_ReservationStatusHistory_ChangedByUser",
                "([Actor] IN (1, 2) AND [ChangedByUserId] IS NOT NULL) OR ([Actor] = 3 AND [ChangedByUserId] IS NULL)");
        });
    }
}
