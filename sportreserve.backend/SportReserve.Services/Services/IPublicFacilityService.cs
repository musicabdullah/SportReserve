using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

// Objekti kako ih vidi mobilna aplikacija: samo oni u kojima se stvarno može rezervisati.
public interface IPublicFacilityService
{
    Task<PagedResult<PublicFacilityResponse>> GetPagedAsync(PublicFacilitySearchObject search, CancellationToken cancellationToken);

    Task<PublicFacilityDetailsResponse> GetDetailsAsync(int id, CancellationToken cancellationToken);
}
