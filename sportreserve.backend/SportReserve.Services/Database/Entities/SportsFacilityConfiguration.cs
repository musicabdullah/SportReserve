using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class SportsFacilityConfiguration : IEntityTypeConfiguration<SportsFacility>
{
    public void Configure(EntityTypeBuilder<SportsFacility> builder)
    {
        builder.Property(facility => facility.Name).IsRequired().HasMaxLength(150);
        builder.Property(facility => facility.Address).IsRequired().HasMaxLength(200);
        builder.Property(facility => facility.Description).HasMaxLength(1000);
        builder.Property(facility => facility.Phone).IsRequired().HasMaxLength(20);
        builder.Property(facility => facility.WorkingHours).IsRequired().HasMaxLength(100);

        builder.HasOne(facility => facility.City).WithMany()
            .HasForeignKey(facility => facility.CityId).OnDelete(DeleteBehavior.Restrict);
    }
}
