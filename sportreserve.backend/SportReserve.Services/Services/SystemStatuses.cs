using Microsoft.EntityFrameworkCore;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

internal static class SystemStatuses
{
    // Sistemski statusi po kodu. State machine iz njih uzima samo Id i kod, pa se ne prate.
    public static async Task<IReadOnlyDictionary<string, ReservationStatus>> LoadAsync(
        SportReserveDbContext context, CancellationToken cancellationToken) =>
        await context.ReservationStatuses
            .AsNoTracking()
            .Where(status => status.Code != null)
            .ToDictionaryAsync(status => status.Code!, cancellationToken);
}
