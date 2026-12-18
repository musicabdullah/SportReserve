using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class UserConfiguration : IEntityTypeConfiguration<User>
{
    public void Configure(EntityTypeBuilder<User> builder)
    {
        builder.Property(user => user.FirstName).IsRequired().HasMaxLength(50);
        builder.Property(user => user.LastName).IsRequired().HasMaxLength(50);
        builder.Property(user => user.Username).IsRequired().HasMaxLength(50);
        builder.Property(user => user.Email).IsRequired().HasMaxLength(256);
        builder.Property(user => user.Phone).IsRequired().HasMaxLength(20);
        builder.Property(user => user.PasswordHash).IsRequired().HasMaxLength(128);
        builder.Property(user => user.PasswordSalt).IsRequired().HasMaxLength(128);
        builder.Property(user => user.ProfileImageContentType).HasMaxLength(50);

        builder.HasIndex(user => user.Username).IsUnique();
        builder.HasIndex(user => user.Email).IsUnique();

        builder.HasOne(user => user.Role).WithMany()
            .HasForeignKey(user => user.RoleId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(user => user.City).WithMany()
            .HasForeignKey(user => user.CityId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table => table.HasCheckConstraint(
            "CK_Users_ProfileImage",
            "([ProfileImage] IS NULL AND [ProfileImageContentType] IS NULL) OR ([ProfileImage] IS NOT NULL AND [ProfileImageContentType] IS NOT NULL)"));
    }
}
