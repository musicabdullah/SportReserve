using Microsoft.EntityFrameworkCore;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Tests.Facilities;

// Objekti, tereni i rezervacije za testove. Šifarnici imaju jedinstven naziv, pa ih test imenuje sam.
internal sealed class FacilityTestData(SportReserveDbContext context)
{
    private SurfaceType? _surfaceType;
    private CourtType? _courtType;
    private int _reservationNumber;

    public async Task<City> CityAsync(string name, bool isActive = true) =>
        await AddAsync(new City { Name = name, PostalCode = "88000", IsActive = isActive });

    public async Task<Sport> SportAsync(string name, bool isActive = true) =>
        await AddAsync(new Sport { Name = name, IsActive = isActive });

    public async Task<SurfaceType> SurfaceTypeAsync(string name, bool isActive = true) =>
        await AddAsync(new SurfaceType { Name = name, IsActive = isActive });

    public async Task<CourtType> CourtTypeAsync(string name, bool isActive = true) =>
        await AddAsync(new CourtType { Name = name, IsActive = isActive });

    public async Task<SportsFacility> FacilityAsync(
        string name, City city, bool isActive = true, string address = "Ulica 1") =>
        await AddAsync(new SportsFacility
        {
            Name = name, Address = address, Phone = "036 000 000", WorkingHours = "08-22", City = city, IsActive = isActive,
        });

    public async Task<Court> CourtAsync(
        SportsFacility facility, Sport sport, decimal price = 50m, bool isActive = true, string name = "Teren 1")
    {
        _surfaceType ??= await SurfaceTypeAsync("Parket");
        _courtType ??= await CourtTypeAsync("Zatvoreni");
        return await AddAsync(new Court
        {
            Name = name, Capacity = 10, SlotDurationMinutes = 60, Price = price, IsActive = isActive,
            SportsFacility = facility, Sport = sport, SurfaceType = _surfaceType, CourtType = _courtType,
        });
    }

    // SQLite ne generiše rowversion, a EF ga ne šalje u INSERT, pa rezervacija ide direktnim SQL-om (kao u ReferenceRulesTests).
    public async Task ReservationAsync(Court court, string statusCode, DateTime startUtc, bool holdsSlot = false)
    {
        var status = await context.ReservationStatuses.FirstOrDefaultAsync(entity => entity.Code == statusCode)
            ?? await AddAsync(new ReservationStatus { Name = statusCode, Code = statusCode, Color = "#475569", IsSystem = true });
        var userId = await context.Users.Select(user => user.Id).FirstAsync();
        var number = $"SR-TEST-{++_reservationNumber}";

        await context.Database.ExecuteSqlInterpolatedAsync($"""
            INSERT INTO Reservations (ReservationNumber, StartUtc, EndUtc, Price, HoldExpiresUtc, HoldsSlot, RowVersion,
                UserId, CourtId, ReservationStatusId, CreatedAt)
            VALUES ({number}, {startUtc}, {startUtc.AddHours(1)}, 50, {startUtc}, {holdsSlot}, X'01', {userId}, {court.Id}, {status.Id}, {startUtc})
            """);
    }

    public async Task<BlockReason> BlockReasonAsync(string name, bool isActive = true) =>
        await AddAsync(new BlockReason { Name = name, IsActive = isActive });

    private async Task<T> AddAsync<T>(T entity)
        where T : class
    {
        context.Add(entity);
        await context.SaveChangesAsync();
        return entity;
    }
}
