using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IDashboardService
{
    Task<DashboardResponse> GetAsync(DashboardSearchObject search, CancellationToken cancellationToken);
}
