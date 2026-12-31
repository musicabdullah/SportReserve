using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IDashboardService
{
    Task<DashboardResponse> GetAsync(PeriodSearchObject search, CancellationToken cancellationToken);
}
