using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

internal static class ReservationSaves
{
    // RowVersion odbija izmjenu ako je rezervaciju u međuvremenu promijenio neko drugi (npr. istek u Workeru).
    public static async Task SaveReservationsAsync(this SportReserveDbContext context, CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new ConflictException(ReservationService.ChangedMessage);
        }
    }
}
