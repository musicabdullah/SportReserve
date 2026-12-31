using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class PasswordResetCodeConfiguration : IEntityTypeConfiguration<PasswordResetCode>
{
    public void Configure(EntityTypeBuilder<PasswordResetCode> builder)
    {
        builder.Property(code => code.CodeHash).IsRequired().HasMaxLength(128);
        builder.Property(code => code.CodeSalt).IsRequired().HasMaxLength(128);

        builder.HasOne(code => code.User).WithMany()
            .HasForeignKey(code => code.UserId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table => table.HasCheckConstraint("CK_PasswordResetCodes_FailedAttempts", "[FailedAttempts] >= 0"));
    }
}
