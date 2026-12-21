using MapsterMapper;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

// Pretraga po nazivu, filter aktivnih, sortiranje po nazivu i keš, zajednički za sve šifarnike.
// Keš je samo ovdje: šifarnici su isti za svakog korisnika i mijenjaju se samo kroz ovaj servis.
public abstract class BaseReferenceService<TModel, TSearch, TEntity, TInsert, TUpdate>(
    SportReserveDbContext context,
    IMapper mapper,
    ReferenceDataCache cache)
    : BaseCRUDService<TModel, TSearch, TEntity, TInsert, TUpdate>(context, mapper)
    where TSearch : ReferenceSearchObject
    where TEntity : ReferenceEntity
    where TInsert : class
    where TUpdate : class
{
    public override Task<PagedResult<TModel>> GetPagedAsync(TSearch search, CancellationToken cancellationToken)
    {
        // U keš ide samo prva stranica bez filtera; kombinacija filtera ima previše.
        if (search.Page == 1 && !HasFilters(search))
        {
            return cache.GetOrCreateAsync<TEntity, PagedResult<TModel>>(
                $"page1:{search.PageSize}", () => QueryPageAsync(search, cancellationToken));
        }

        return QueryPageAsync(search, cancellationToken);
    }

    protected override IQueryable<TEntity> AddFilter(IQueryable<TEntity> query, TSearch search)
    {
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(entity => entity.Name.Contains(fts));
        }

        if (search.IsActive.HasValue)
        {
            query = query.Where(entity => entity.IsActive == search.IsActive.Value);
        }

        return query;
    }

    // Servis koji doda filter u AddFilter dodaje ga i ovdje, da filtrirana lista ne ide u keš.
    protected virtual bool HasFilters(TSearch search) =>
        !string.IsNullOrWhiteSpace(search.Fts) || search.IsActive.HasValue;

    protected override IQueryable<TEntity> ApplyOrdering(IQueryable<TEntity> query) => query.OrderBy(entity => entity.Name);

    protected override void OnChanged() => cache.Invalidate<TEntity>();
}
