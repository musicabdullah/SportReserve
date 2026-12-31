using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class ReservationConfiguration : IEntityTypeConfiguration<Reservation>
{
    public void Configure(EntityTypeBuilder<Reservation> builder)
    {
        builder.Property(reservation => reservation.ReservationNumber).IsRequired().HasMaxLength(20);
        builder.Property(reservation => reservation.Price).HasPrecision(10, 2);
        builder.Property(reservation => reservation.Note).HasMaxLength(500);
        builder.Property(reservation => reservation.RowVersion).IsRowVersion();

        builder.HasIndex(reservation => reservation.ReservationNumber).IsUnique();
        builder.HasIndex(reservation => new { reservation.CourtId, reservation.StartUtc })
            .IsUnique()
            .HasFilter("[HoldsSlot] = 1");

        builder.HasOne(reservation => reservation.User).WithMany()
            .HasForeignKey(reservation => reservation.UserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(reservation => reservation.Court).WithMany()
            .HasForeignKey(reservation => reservation.CourtId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(reservation => reservation.ReservationStatus).WithMany()
            .HasForeignKey(reservation => reservation.ReservationStatusId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table =>
        {
            table.HasCheckConstraint("CK_Reservations_Time", "[StartUtc] < [EndUtc]");
            table.HasCheckConstraint("CK_Reservations_Price", "[Price] >= 0");
        });
    }
}
