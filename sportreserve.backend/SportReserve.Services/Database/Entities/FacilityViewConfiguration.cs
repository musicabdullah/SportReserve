using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class FacilityViewConfiguration : IEntityTypeConfiguration<FacilityView>
{
    public void Configure(EntityTypeBuilder<FacilityView> builder)
    {
        builder.HasOne(view => view.User).WithMany()
            .HasForeignKey(view => view.UserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(view => view.SportsFacility).WithMany()
            .HasForeignKey(view => view.SportsFacilityId).OnDelete(DeleteBehavior.Restrict);
    }
}
