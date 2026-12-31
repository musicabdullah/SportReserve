using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class SportConfiguration : ReferenceEntityConfiguration<Sport>
{
    public override void Configure(EntityTypeBuilder<Sport> builder)
    {
        base.Configure(builder);

        builder.Property(sport => sport.Description).HasMaxLength(500);
    }
}
