using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

// Objekat i teren smiju pokazivati samo na aktivan šifarnik. Greška ide uz polje forme, kao validacija requesta.
internal static class ReferenceChecks
{
    public static Task<bool> IsActiveAsync<TEntity>(SportReserveDbContext context, int id, CancellationToken cancellationToken)
        where TEntity : ReferenceEntity =>
        context.Set<TEntity>().AnyAsync(entity => entity.Id == id && entity.IsActive, cancellationToken);

    public static void ThrowIfAny(Dictionary<string, string[]> errors)
    {
        if (errors.Count > 0)
        {
            throw new ValidationException(ValidationException.DefaultMessage, errors);
        }
    }
}
