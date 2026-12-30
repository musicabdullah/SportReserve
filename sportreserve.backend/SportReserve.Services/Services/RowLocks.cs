using Microsoft.EntityFrameworkCore;
using SportReserve.Services.Database;

namespace SportReserve.Services.Services;

// Prazna izmjena reda ga zaključava do kraja transakcije. Redoslijed je svuda isti: teren, korisnik, pa
// rezervacija, da se zahtjevi ne mogu mimoići ni zaglaviti jedan drugog. Blokada, raspored i izmjena terena ili
// objekta zaključavaju samo terene, a otkazivanje i deaktivacija računa kreću od korisnika.
internal static class RowLocks
{
    public static Task<int> LockCourtAsync(SportReserveDbContext context, int courtId, CancellationToken cancellationToken) =>
        context.Courts
            .Where(court => court.Id == courtId)
            .ExecuteUpdateAsync(setters => setters.SetProperty(court => court.IsActive, court => court.IsActive), cancellationToken);

    // Svi tereni objekta jednom naredbom, da se ne može deaktivirati objekat dok se na nekom od njih potvrđuje termin.
    public static Task<int> LockFacilityCourtsAsync(SportReserveDbContext context, int facilityId, CancellationToken cancellationToken) =>
        context.Courts
            .Where(court => court.SportsFacilityId == facilityId)
            .ExecuteUpdateAsync(setters => setters.SetProperty(court => court.IsActive, court => court.IsActive), cancellationToken);

    public static Task<int> LockUserAsync(SportReserveDbContext context, int userId, CancellationToken cancellationToken) =>
        context.Users
            .Where(user => user.Id == userId)
            .ExecuteUpdateAsync(setters => setters.SetProperty(user => user.IsActive, user => user.IsActive), cancellationToken);
}
