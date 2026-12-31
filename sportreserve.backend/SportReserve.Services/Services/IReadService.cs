using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IReadService<TModel, in TSearch>
    where TSearch : BaseSearchObject
{
    Task<PagedResult<TModel>> GetPagedAsync(TSearch search, CancellationToken cancellationToken);

    Task<TModel> GetByIdAsync(int id, CancellationToken cancellationToken);
}
