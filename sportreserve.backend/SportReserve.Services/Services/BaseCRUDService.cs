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
    public async Task<TModel> InsertAsync(TInsert request, CancellationToken cancellationToken)
    {
        var entity = Mapper.Map<TEntity>(request);
        await BeforeInsertAsync(entity, request, cancellationToken);

        Context.Add(entity);
        await Context.SaveChangesAsync(cancellationToken);
        OnChanged();

        return Mapper.Map<TModel>(entity);
    }

    public async Task<TModel> UpdateAsync(int id, TUpdate request, CancellationToken cancellationToken)
    {
        var entity = await FindAsync(id, cancellationToken);
        // Prije mapiranja, da pravilo vidi staru vrijednost.
        await BeforeUpdateAsync(entity, request, cancellationToken);
        Mapper.Map(request, entity);

        await Context.SaveChangesAsync(cancellationToken);
        OnChanged();

        return Mapper.Map<TModel>(entity);
    }

    public async Task DeleteAsync(int id, CancellationToken cancellationToken)
    {
        var entity = await FindAsync(id, cancellationToken);
        await BeforeDeleteAsync(entity, cancellationToken);

        Context.Remove(entity);
        await Context.SaveChangesAsync(cancellationToken);
        OnChanged();
    }

    protected virtual Task BeforeInsertAsync(TEntity entity, TInsert request, CancellationToken cancellationToken) =>
        Task.CompletedTask;

    protected virtual Task BeforeUpdateAsync(TEntity entity, TUpdate request, CancellationToken cancellationToken) =>
        Task.CompletedTask;

    protected virtual Task BeforeDeleteAsync(TEntity entity, CancellationToken cancellationToken) =>
        Task.CompletedTask;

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

    private async Task<TEntity> FindAsync(int id, CancellationToken cancellationToken) =>
        await Context.Set<TEntity>().FirstOrDefaultAsync(entity => entity.Id == id, cancellationToken)
        ?? throw new NotFoundException(NotFoundMessage);
}
