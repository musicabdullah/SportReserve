using Mapster;
using SportReserve.Model.Responses;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

// Pravila koja Mapster ne može izvesti iz naziva. Ostala mapiranja idu po konvenciji (npr. CityName iz City.Name).
public static class MappingConfig
{
    public static TypeAdapterConfig Create()
    {
        var config = new TypeAdapterConfig();

        config.NewConfig<SportsFacility, FacilityResponse>()
            .Map(response => response.Sports, facility => facility.Courts
                .OrderBy(court => court.Sport.Name).Select(court => court.Sport.Name).ToList())
            .Map(response => response.CourtCount, facility => facility.Courts.Count);

        config.NewConfig<CourtBlock, CourtBlockResponse>()
            .Map(response => response.SportsFacilityId, block => block.Court.SportsFacilityId)
            .Map(response => response.SportsFacilityName, block => block.Court.SportsFacility.Name);

        return config;
    }
}
