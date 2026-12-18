using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using SportReserve.Model.Constants;

namespace SportReserve.Services.Database.Entities;

public class ReservationStatusConfiguration : ReferenceEntityConfiguration<ReservationStatus>
{
    public override void Configure(EntityTypeBuilder<ReservationStatus> builder)
    {
        base.Configure(builder);

        builder.Property(status => status.Code).HasMaxLength(50);
        builder.Property(status => status.Description).HasMaxLength(500);
        builder.Property(status => status.Color).IsRequired().HasMaxLength(7);

        builder.HasIndex(status => status.Code).IsUnique().HasFilter("[Code] IS NOT NULL");

        builder.ToTable(table =>
        {
            table.HasCheckConstraint(
                "CK_ReservationStatuses_CodeOnlyForSystem",
                "([IsSystem] = 1 AND [Code] IS NOT NULL) OR ([IsSystem] = 0 AND [Code] IS NULL)");
            table.HasCheckConstraint(
                "CK_ReservationStatuses_CancelledHasNoValue",
                $"[Code] <> '{ReservationStatusCodes.Cancelled}' OR [CountsTowardsValue] = 0");
        });
    }
}
