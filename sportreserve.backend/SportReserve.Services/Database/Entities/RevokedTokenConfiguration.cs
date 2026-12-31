using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class RevokedTokenConfiguration : IEntityTypeConfiguration<RevokedToken>
{
    public void Configure(EntityTypeBuilder<RevokedToken> builder)
    {
        builder.HasIndex(token => token.Jti).IsUnique();

        builder.HasOne(token => token.User).WithMany()
            .HasForeignKey(token => token.UserId).OnDelete(DeleteBehavior.Restrict);
    }
}
