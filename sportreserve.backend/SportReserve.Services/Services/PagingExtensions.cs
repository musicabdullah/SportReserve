using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public static class PagingExtensions
{
    // Upit mora biti sortiran, inače stranice nisu stabilne.
    public static async Task<PagedResult<T>> ToPagedResultAsync<T>(
        this IQueryable<T> query, BaseSearchObject search, CancellationToken cancellationToken)
    {
        var totalCount = await query.CountAsync(cancellationToken);
        var items = await query
            .Skip((search.Page - 1) * search.PageSize)
            .Take(search.PageSize)
            .ToListAsync(cancellationToken);

        return new PagedResult<T>(items, totalCount, search.Page, search.PageSize);
    }
}
