using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class EmailNotificationConfiguration : IEntityTypeConfiguration<EmailNotification>
{
    public void Configure(EntityTypeBuilder<EmailNotification> builder)
    {
        builder.Property(notification => notification.RecipientEmail).IsRequired().HasMaxLength(256);
        builder.Property(notification => notification.Error).HasMaxLength(1000);

        builder.HasIndex(notification => notification.MessageId).IsUnique();

        builder.HasOne(notification => notification.User).WithMany()
            .HasForeignKey(notification => notification.UserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(notification => notification.Reservation).WithMany()
            .HasForeignKey(notification => notification.ReservationId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table =>
        {
            table.HasCheckConstraint("CK_EmailNotifications_Type", "[Type] BETWEEN 1 AND 4");
            table.HasCheckConstraint("CK_EmailNotifications_Status", "[Status] BETWEEN 1 AND 3");
            table.HasCheckConstraint("CK_EmailNotifications_Attempts", "[Attempts] >= 0");
        });
    }
}
