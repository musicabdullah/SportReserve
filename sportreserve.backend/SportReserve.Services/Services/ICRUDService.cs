using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface ICRUDService<TModel, in TSearch, in TInsert, in TUpdate> : IReadService<TModel, TSearch>
    where TSearch : BaseSearchObject
{
    Task<TModel> InsertAsync(TInsert request, CancellationToken cancellationToken);

    Task<TModel> UpdateAsync(int id, TUpdate request, CancellationToken cancellationToken);

    Task DeleteAsync(int id, CancellationToken cancellationToken);

    Task<IReadOnlyList<int>> GetUsedIdsAsync(UsedIdsSearchObject search, CancellationToken cancellationToken);
}
