using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class CourtConfiguration : IEntityTypeConfiguration<Court>
{
    public void Configure(EntityTypeBuilder<Court> builder)
    {
        builder.Property(court => court.Name).IsRequired().HasMaxLength(100);
        builder.Property(court => court.Price).HasPrecision(10, 2);

        builder.HasOne(court => court.SportsFacility).WithMany(facility => facility.Courts)
            .HasForeignKey(court => court.SportsFacilityId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(court => court.Sport).WithMany()
            .HasForeignKey(court => court.SportId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(court => court.SurfaceType).WithMany()
            .HasForeignKey(court => court.SurfaceTypeId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(court => court.CourtType).WithMany()
            .HasForeignKey(court => court.CourtTypeId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table =>
        {
            table.HasCheckConstraint("CK_Courts_SlotDurationMinutes", "[SlotDurationMinutes] IN (30, 60, 90)");
            table.HasCheckConstraint("CK_Courts_Capacity", "[Capacity] > 0");
            table.HasCheckConstraint("CK_Courts_Price", "[Price] >= 0");
        });
    }
}
