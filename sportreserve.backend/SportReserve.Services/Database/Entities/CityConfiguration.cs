using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class CityConfiguration : ReferenceEntityConfiguration<City>
{
    public override void Configure(EntityTypeBuilder<City> builder)
    {
        base.Configure(builder);

        builder.Property(city => city.PostalCode).IsRequired().HasMaxLength(10);
    }
}
