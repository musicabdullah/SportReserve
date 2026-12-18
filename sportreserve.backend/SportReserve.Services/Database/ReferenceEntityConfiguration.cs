using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database;

public abstract class ReferenceEntityConfiguration<TEntity> : IEntityTypeConfiguration<TEntity>
    where TEntity : ReferenceEntity
{
    public virtual void Configure(EntityTypeBuilder<TEntity> builder)
    {
        builder.Property(entity => entity.Name).IsRequired().HasMaxLength(100);
        builder.HasIndex(entity => entity.Name).IsUnique();
    }
}
