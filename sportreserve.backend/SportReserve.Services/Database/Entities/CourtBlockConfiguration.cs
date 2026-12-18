using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class CourtBlockConfiguration : IEntityTypeConfiguration<CourtBlock>
{
    public void Configure(EntityTypeBuilder<CourtBlock> builder)
    {
        builder.Property(block => block.Note).HasMaxLength(500);

        builder.HasOne(block => block.Court).WithMany(court => court.Blocks)
            .HasForeignKey(block => block.CourtId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(block => block.BlockReason).WithMany()
            .HasForeignKey(block => block.BlockReasonId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table => table.HasCheckConstraint("CK_CourtBlocks_Time", "[StartTime] < [EndTime]"));
    }
}
