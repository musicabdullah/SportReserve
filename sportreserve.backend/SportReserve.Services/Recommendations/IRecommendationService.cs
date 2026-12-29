using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Recommendations;

public interface IRecommendationService
{
    Task<IReadOnlyList<RecommendationResponse>> GetAsync(RecommendationSearchObject search, CancellationToken cancellationToken);
}
