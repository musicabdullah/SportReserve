using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

public abstract class BaseCRUDService<TModel, TSearch, TEntity, TInsert, TUpdate>(
    SportReserveDbContext context,
    IMapper mapper)
    : BaseReadService<TModel, TSearch, TEntity>(context, mapper), ICRUDService<TModel, TSearch, TInsert, TUpdate>
    where TSearch : BaseSearchObject
    where TEntity : BaseEntity
    where TInsert : class
    where TUpdate : class
{
    // Zapisi koje brisanje odbija jer se koriste (isti uslov provjerava BeforeDeleteAsync). Bez uslova se zapis ne koristi nigdje.
    protected virtual Expression<Func<TEntity, bool>> InUse => _ => false;

    public virtual async Task<TModel> InsertAsync(TInsert request, CancellationToken cancellationToken)
    {
        var entity = Mapper.Map<TEntity>(request);
        await BeforeInsertAsync(entity, request, cancellationToken);

        Context.Add(entity);
        await SaveAsync(cancellationToken);
        OnChanged();

        return await MapResultAsync(entity, cancellationToken);
    }

    public virtual async Task<TModel> UpdateAsync(int id, TUpdate request, CancellationToken cancellationToken)
    {
        var entity = await FindAsync(id, cancellationToken);
        // Prije mapiranja, da pravilo vidi staru vrijednost.
        await BeforeUpdateAsync(entity, request, cancellationToken);
        Mapper.Map(request, entity);

        await SaveAsync(cancellationToken);
        OnChanged();

        return await MapResultAsync(entity, cancellationToken);
    }

    public async Task DeleteAsync(int id, CancellationToken cancellationToken)
    {
        var entity = await FindAsync(id, cancellationToken);
        await BeforeDeleteAsync(entity, cancellationToken);

        Context.Remove(entity);
        await SaveAsync(cancellationToken);
        OnChanged();
    }

    // Lista po ovome unaprijed onemogući brisanje. Nije polje u DTO-u, jer se šifarnici keširaju, a upotreba se mijenja mimo njih.
    public async Task<IReadOnlyList<int>> GetUsedIdsAsync(UsedIdsSearchObject search, CancellationToken cancellationToken) =>
        await Context.Set<TEntity>()
            .Where(entity => search.Ids.Contains(entity.Id))
            .Where(InUse)
            .Select(entity => entity.Id)
            .ToListAsync(cancellationToken);

    protected virtual Task BeforeInsertAsync(TEntity entity, TInsert request, CancellationToken cancellationToken) =>
        Task.CompletedTask;

    protected virtual Task BeforeUpdateAsync(TEntity entity, TUpdate request, CancellationToken cancellationToken) =>
        Task.CompletedTask;

    protected virtual Task BeforeDeleteAsync(TEntity entity, CancellationToken cancellationToken) =>
        Task.CompletedTask;

    // Odgovor na insert i update. Servis čiji DTO čita povezane tabele (naziv grada, sportovi) ga ponovo čita iz baze,
    // jer upravo upisan entitet nema učitane navigacije.
    protected virtual Task<TModel> MapResultAsync(TEntity entity, CancellationToken cancellationToken) =>
        Task.FromResult(Mapper.Map<TModel>(entity));

    // Poziva se poslije svakog uspješnog upisa; šifarnici ovdje poništavaju keš.
    protected virtual void OnChanged()
    {
    }

    // Korišten zapis se ne briše nego deaktivira (PR-8). Poruka nabraja samo ono što ga stvarno koristi.
    protected static void ThrowIfInUse(string label, params (string Usage, int Count)[] usages)
    {
        var used = usages.Where(usage => usage.Count > 0).Select(usage => $"{usage.Usage} ({usage.Count})").ToList();
        if (used.Count > 0)
        {
            throw new BusinessException(
                $"{label} se ne može obrisati jer ga koriste: {string.Join(", ", used)}. Umjesto brisanja ga deaktivirajte.");
        }
    }

    // Provjere prije upisa daju konkretnu poruku. Ovdje stiže samo ono što je drugi zahtjev promijenio poslije njih:
    // zauzet naziv, zapis koji se u međuvremenu počeo koristiti ili je već obrisan.
    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await Context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException exception)
            when (exception is DbUpdateConcurrencyException || DbErrors.IsConstraintViolation(exception))
        {
            throw new ConflictException("Podaci su u međuvremenu promijenjeni. Osvježite listu i pokušajte ponovo.");
        }
    }

    private async Task<TEntity> FindAsync(int id, CancellationToken cancellationToken) =>
        await Context.Set<TEntity>().FirstOrDefaultAsync(entity => entity.Id == id, cancellationToken)
        ?? throw new NotFoundException(NotFoundMessage);
}
