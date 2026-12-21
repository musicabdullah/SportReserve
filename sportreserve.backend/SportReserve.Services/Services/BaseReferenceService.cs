using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

// Pretraga po nazivu, filter aktivnih, sortiranje po nazivu, jedinstven naziv i keš, zajednički za sve šifarnike.
// Keš je samo ovdje: šifarnici su isti za svakog korisnika i mijenjaju se samo kroz ovaj servis.
public abstract class BaseReferenceService<TModel, TSearch, TEntity, TInsert, TUpdate>(
    SportReserveDbContext context,
    IMapper mapper,
    ReferenceDataCache cache)
    : BaseCRUDService<TModel, TSearch, TEntity, TInsert, TUpdate>(context, mapper)
    where TSearch : ReferenceSearchObject
    where TEntity : ReferenceEntity
    where TInsert : ReferenceRequest
    where TUpdate : ReferenceRequest
{
    // Naziv šifarnika u porukama, npr. "Grad" u "Grad Mostar već postoji.".
    protected abstract string Label { get; }

    public override Task<PagedResult<TModel>> GetPagedAsync(TSearch search, CancellationToken cancellationToken)
    {
        // U keš ide samo prva stranica bez pretrage, posebno za svaku vrijednost IsActive; mobilna uvijek traži aktivne.
        if (search.Page == 1 && !HasFilters(search))
        {
            return cache.GetOrCreateAsync<TEntity, PagedResult<TModel>>(
                $"page1:{search.PageSize}:{search.IsActive}", () => QueryPageAsync(search, cancellationToken));
        }

        return QueryPageAsync(search, cancellationToken);
    }

    // Konkretni servis koji ima svoja pravila prvo poziva ovu metodu.
    protected override async Task BeforeInsertAsync(TEntity entity, TInsert request, CancellationToken cancellationToken)
    {
        entity.Name = entity.Name.Trim();
        await ThrowIfNameTakenAsync(entity.Name, excludedId: null, cancellationToken);
    }

    // Prije mapiranja, pa se trimovani naziv iz requesta prepiše na zapis.
    protected override async Task BeforeUpdateAsync(TEntity entity, TUpdate request, CancellationToken cancellationToken)
    {
        request.Name = request.Name.Trim();
        await ThrowIfNameTakenAsync(request.Name, entity.Id, cancellationToken);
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

    // Filter koji nije dio ključa keša (IsActive jeste). Servis koji doda filter u AddFilter dodaje ga i ovdje.
    protected virtual bool HasFilters(TSearch search) => !string.IsNullOrWhiteSpace(search.Fts);

    protected override IQueryable<TEntity> ApplyOrdering(IQueryable<TEntity> query) => query.OrderBy(entity => entity.Name);

    protected override void OnChanged() => cache.Invalidate<TEntity>();

    // Unique indeks na Name je zadnja odbrana; ovdje korisnik dobija poruku umjesto greške baze.
    private async Task ThrowIfNameTakenAsync(string name, int? excludedId, CancellationToken cancellationToken)
    {
        var taken = await Context.Set<TEntity>()
            .AnyAsync(entity => entity.Name == name && entity.Id != excludedId, cancellationToken);
        if (taken)
        {
            throw new ConflictException($"{Label} {name} već postoji.");
        }
    }
}
