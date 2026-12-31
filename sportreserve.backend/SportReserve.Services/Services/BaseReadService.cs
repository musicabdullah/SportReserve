using Mapster;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

public abstract class BaseReadService<TModel, TSearch, TEntity>(SportReserveDbContext context, IMapper mapper)
    : IReadService<TModel, TSearch>
    where TSearch : BaseSearchObject
    where TEntity : BaseEntity
{
    protected SportReserveDbContext Context { get; } = context;

    protected IMapper Mapper { get; } = mapper;

    protected abstract string NotFoundMessage { get; }

    public virtual Task<PagedResult<TModel>> GetPagedAsync(TSearch search, CancellationToken cancellationToken) =>
        QueryPageAsync(search, cancellationToken);

    public async Task<TModel> GetByIdAsync(int id, CancellationToken cancellationToken) =>
        await Context.Set<TEntity>()
            .AsNoTracking()
            .Where(entity => entity.Id == id)
            .ProjectToType<TModel>(Mapper.Config)
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException(NotFoundMessage);

    protected virtual IQueryable<TEntity> AddFilter(IQueryable<TEntity> query, TSearch search) => query;

    protected virtual IQueryable<TEntity> ApplyOrdering(IQueryable<TEntity> query) => query.OrderBy(entity => entity.Id);

    protected Task<PagedResult<TModel>> QueryPageAsync(TSearch search, CancellationToken cancellationToken) =>
        ApplyOrdering(AddFilter(Context.Set<TEntity>().AsNoTracking(), search))
            .ProjectToType<TModel>(Mapper.Config)
            .ToPagedResultAsync(search, cancellationToken);
}
