using Mapster;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Reference;

public sealed class ReferenceRulesTests : IAsyncLifetime
{
    private readonly MemoryCache _memoryCache = new(new MemoryCacheOptions());
    private readonly IMapper _mapper = new Mapper(new TypeAdapterConfig());
    private ReferenceDataCache _cache = null!;
    private SqliteTestDatabase _database = null!;
    private SportReserveDbContext _context = null!;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        _context = _database.CreateContext();
        _cache = new ReferenceDataCache(_memoryCache);
    }

    public async Task DisposeAsync()
    {
        await _context.DisposeAsync();
        await _database.DisposeAsync();
        _memoryCache.Dispose();
    }

    [Fact]
    public async Task Insert_DuplicateName_IsFieldError()
    {
        var service = new CityService(_context, _mapper, _cache);
        await service.InsertAsync(City("Mostar"), CancellationToken.None);

        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => service.InsertAsync(City("  Mostar "), CancellationToken.None));

        Assert.Equal("Grad Mostar već postoji.", NameError(exception));
    }

    [Fact]
    public async Task Insert_TrimsName()
    {
        var city = await new CityService(_context, _mapper, _cache).InsertAsync(City("  Tuzla "), CancellationToken.None);

        Assert.Equal("Tuzla", city.Name);
    }

    [Fact]
    public async Task Update_KeepingOwnName_Succeeds_ButTakingOtherName_IsFieldError()
    {
        var service = new CityService(_context, _mapper, _cache);
        var mostar = await service.InsertAsync(City("Mostar"), CancellationToken.None);
        await service.InsertAsync(City("Tuzla"), CancellationToken.None);

        await service.UpdateAsync(mostar.Id, City("Mostar", postalCode: "88001"), CancellationToken.None);
        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => service.UpdateAsync(mostar.Id, City("Tuzla"), CancellationToken.None));

        Assert.Equal("Grad Tuzla već postoji.", NameError(exception));
    }

    [Fact]
    public async Task Delete_UsedCity_ListsFacilitiesAndUsers()
    {
        var service = new CityService(_context, _mapper, _cache);
        var city = await service.InsertAsync(City("Mostar"), CancellationToken.None);
        _context.SportsFacilities.Add(NewFacility(city.Id));
        (await _context.Users.FirstAsync()).CityId = city.Id;
        await _context.SaveChangesAsync();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => service.DeleteAsync(city.Id, CancellationToken.None));

        Assert.Equal(
            "Grad Mostar se ne može obrisati jer ga koriste: objekti (1), korisnici (1). Umjesto brisanja ga deaktivirajte.",
            exception.Message);
    }

    [Fact]
    public async Task Delete_UnusedCity_Succeeds()
    {
        var service = new CityService(_context, _mapper, _cache);
        var city = await service.InsertAsync(City("Mostar"), CancellationToken.None);

        await service.DeleteAsync(city.Id, CancellationToken.None);

        Assert.False(await _context.Cities.AnyAsync(entity => entity.Id == city.Id));
    }

    [Fact]
    public async Task Deactivate_SportWithActiveCourt_IsRefused()
    {
        var court = await AddCourtAsync();
        var service = new SportService(_context, _mapper, _cache);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => service.UpdateAsync(
            court.SportId, new SportRequest { Name = "Fudbal", IsActive = false }, CancellationToken.None));

        Assert.Equal("Sport Fudbal se ne može deaktivirati dok ima aktivnih terena (1).", exception.Message);
    }

    [Fact]
    public async Task Deactivate_SportWithOnlyInactiveCourt_Succeeds()
    {
        var court = await AddCourtAsync();
        court.IsActive = false;
        await _context.SaveChangesAsync();

        var sport = await new SportService(_context, _mapper, _cache).UpdateAsync(
            court.SportId, new SportRequest { Name = "Fudbal", IsActive = false }, CancellationToken.None);

        Assert.False(sport.IsActive);
    }

    [Fact]
    public async Task Update_SportToTakenName_IsFieldError()
    {
        var court = await AddCourtAsync();
        _context.Sports.Add(new Sport { Name = "Tenis" });
        await _context.SaveChangesAsync();

        var exception = await Assert.ThrowsAsync<ValidationException>(() => new SportService(_context, _mapper, _cache).UpdateAsync(
            court.SportId, new SportRequest { Name = "Tenis" }, CancellationToken.None));

        Assert.Equal("Sport Tenis već postoji.", NameError(exception));
    }

    [Fact]
    public async Task Delete_UsedSportSurfaceAndCourtType_AreRefused()
    {
        var court = await AddCourtAsync();

        var sport = await Assert.ThrowsAsync<BusinessException>(
            () => new SportService(_context, _mapper, _cache).DeleteAsync(court.SportId, CancellationToken.None));
        var surface = await Assert.ThrowsAsync<BusinessException>(
            () => new SurfaceTypeService(_context, _mapper, _cache).DeleteAsync(court.SurfaceTypeId, CancellationToken.None));
        var courtType = await Assert.ThrowsAsync<BusinessException>(
            () => new CourtTypeService(_context, _mapper, _cache).DeleteAsync(court.CourtTypeId, CancellationToken.None));

        Assert.StartsWith("Sport Fudbal se ne može obrisati jer ga koriste: tereni (1).", sport.Message);
        Assert.StartsWith("Vrsta podloge Parket se ne može obrisati jer ga koriste: tereni (1).", surface.Message);
        Assert.StartsWith("Tip terena Zatvoreni se ne može obrisati jer ga koriste: tereni (1).", courtType.Message);
    }

    [Fact]
    public async Task Delete_UsedBlockAndCancellationReason_AreRefused()
    {
        var court = await AddCourtAsync();
        var status = await AddStatusAsync(ReservationStatusCodes.Cancelled, "Otkazana");
        var blockReason = new BlockReason { Name = "Održavanje" };
        var cancellationReason = new CancellationReason { Name = "Kvar na terenu" };
        _context.CourtBlocks.Add(new CourtBlock
        {
            Court = court, BlockReason = blockReason, Date = new DateOnly(2027, 1, 10),
            StartTime = new TimeOnly(10, 0), EndTime = new TimeOnly(12, 0),
        });
        await _context.SaveChangesAsync();
        _context.ReservationStatusHistory.Add(new ReservationStatusHistory
        {
            ReservationId = await AddReservationAsync(court, status), Actor = StatusChangeActor.System, NewStatus = status, CancellationReason = cancellationReason,
        });
        await _context.SaveChangesAsync();

        var block = await Assert.ThrowsAsync<BusinessException>(
            () => new BlockReasonService(_context, _mapper, _cache).DeleteAsync(blockReason.Id, CancellationToken.None));
        var cancellation = await Assert.ThrowsAsync<BusinessException>(
            () => new CancellationReasonService(_context, _mapper, _cache).DeleteAsync(cancellationReason.Id, CancellationToken.None));

        Assert.StartsWith("Razlog blokade Održavanje se ne može obrisati jer ga koriste: blokade (1).", block.Message);
        Assert.StartsWith("Razlog otkazivanja Kvar na terenu se ne može obrisati jer ga koriste: otkazivanja (1).", cancellation.Message);
    }

    [Fact]
    public async Task Delete_SystemStatus_IsRefused()
    {
        var status = await AddStatusAsync(ReservationStatusCodes.Pending, "Na čekanju");

        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => new ReservationStatusService(_context, _mapper, _cache).DeleteAsync(status.Id, CancellationToken.None));

        Assert.Equal("Sistemski status se ne može obrisati.", exception.Message);
        Assert.True(await _context.ReservationStatuses.AnyAsync(entity => entity.Id == status.Id));
    }

    [Fact]
    public async Task Delete_UsedCustomStatus_ListsReservationsAndHistory()
    {
        var court = await AddCourtAsync();
        var service = new ReservationStatusService(_context, _mapper, _cache);
        var noShow = await service.InsertAsync(Status("Nije se pojavio"), CancellationToken.None);
        var status = await _context.ReservationStatuses.SingleAsync(entity => entity.Id == noShow.Id);
        _context.ReservationStatusHistory.Add(new ReservationStatusHistory
        {
            ReservationId = await AddReservationAsync(court, status), Actor = StatusChangeActor.System, NewStatus = status,
        });
        await _context.SaveChangesAsync();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => service.DeleteAsync(noShow.Id, CancellationToken.None));

        Assert.StartsWith(
            "Status Nije se pojavio se ne može obrisati jer ga koriste: rezervacije (1), historija statusa (1).", exception.Message);
    }

    [Fact]
    public async Task Deactivate_SystemStatus_IsRefused()
    {
        var status = await AddStatusAsync(ReservationStatusCodes.Confirmed, "Potvrđena");

        var exception = await Assert.ThrowsAsync<BusinessException>(() => new ReservationStatusService(_context, _mapper, _cache)
            .UpdateAsync(status.Id, Status("Potvrđena", isActive: false), CancellationToken.None));

        Assert.Equal("Sistemski status se ne može deaktivirati.", exception.Message);
    }

    [Fact]
    public async Task Update_SystemStatus_ChangesNameAndColor_KeepsCode()
    {
        var status = await AddStatusAsync(ReservationStatusCodes.Confirmed, "Potvrđena");

        var updated = await new ReservationStatusService(_context, _mapper, _cache).UpdateAsync(
            status.Id, Status("Plaćena", color: "#123ABC", countsTowardsValue: true), CancellationToken.None);

        Assert.Equal(("Plaćena", "#123ABC", ReservationStatusCodes.Confirmed, true), (updated.Name, updated.Color, updated.Code, updated.IsSystem));
    }

    [Fact]
    public async Task Cancelled_CannotCountTowardsValue()
    {
        var status = await AddStatusAsync(ReservationStatusCodes.Cancelled, "Otkazana");

        var exception = await Assert.ThrowsAsync<BusinessException>(() => new ReservationStatusService(_context, _mapper, _cache)
            .UpdateAsync(status.Id, Status("Otkazana", countsTowardsValue: true), CancellationToken.None));

        Assert.Equal("Status otkazane rezervacije se ne može uračunati u vrijednost.", exception.Message);
    }

    [Fact]
    public async Task Insert_Status_IsNeverSystem()
    {
        var status = await new ReservationStatusService(_context, _mapper, _cache).InsertAsync(
            Status("Nije se pojavio"), CancellationToken.None);

        Assert.Equal((false, null), (status.IsSystem, status.Code));
    }

    [Fact]
    public async Task SystemRole_CannotBeDeletedRenamedOrDeactivated()
    {
        var service = new RoleService(_context, _mapper, _cache);
        var role = await _context.Roles.SingleAsync(entity => entity.Name == AppRoles.User);

        var delete = await Assert.ThrowsAsync<BusinessException>(() => service.DeleteAsync(role.Id, CancellationToken.None));
        var rename = await Assert.ThrowsAsync<BusinessException>(() => service.UpdateAsync(
            role.Id, new ReferenceRequest { Name = "Igrač" }, CancellationToken.None));
        var deactivate = await Assert.ThrowsAsync<BusinessException>(() => service.UpdateAsync(
            role.Id, new ReferenceRequest { Name = AppRoles.User, IsActive = false }, CancellationToken.None));

        Assert.Equal("Sistemska rola se ne može obrisati.", delete.Message);
        Assert.Equal("Sistemskoj roli se ne može promijeniti naziv.", rename.Message);
        Assert.Equal("Sistemska rola se ne može deaktivirati.", deactivate.Message);
    }

    [Fact]
    public async Task Update_RoleToTakenName_IsFieldError()
    {
        var service = new RoleService(_context, _mapper, _cache);
        var role = await service.InsertAsync(new ReferenceRequest { Name = "Recepcija" }, CancellationToken.None);

        var exception = await Assert.ThrowsAsync<ValidationException>(() => service.UpdateAsync(
            role.Id, new ReferenceRequest { Name = AppRoles.Admin }, CancellationToken.None));

        Assert.Equal($"Rola {AppRoles.Admin} već postoji.", NameError(exception));
    }

    [Fact]
    public async Task CustomRole_CanBeRenamedAndDeleted()
    {
        var service = new RoleService(_context, _mapper, _cache);
        var role = await service.InsertAsync(new ReferenceRequest { Name = "Recepcija" }, CancellationToken.None);

        var renamed = await service.UpdateAsync(role.Id, new ReferenceRequest { Name = "Recepcioner" }, CancellationToken.None);
        await service.DeleteAsync(role.Id, CancellationToken.None);

        Assert.Equal(("Recepcioner", false), (renamed.Name, renamed.IsSystem));
        Assert.False(await _context.Roles.AnyAsync(entity => entity.Id == role.Id));
    }

    private static string NameError(ValidationException exception) => Assert.Single(Assert.Single(exception.Errors!, error => error.Key == "name").Value);

    private static CityRequest City(string name, string postalCode = "88000") => new() { Name = name, PostalCode = postalCode };

    private static ReservationStatusRequest Status(
        string name, string color = "#475569", bool countsTowardsValue = false, bool isActive = true) =>
        new() { Name = name, Color = color, CountsTowardsValue = countsTowardsValue, IsActive = isActive };

    private static SportsFacility NewFacility(int cityId) => new()
    {
        Name = "Sportski centar", Address = "Ulica 1", Phone = "036 000 000", WorkingHours = "08-22", CityId = cityId,
    };

    private async Task<ReservationStatus> AddStatusAsync(string code, string name)
    {
        var status = new ReservationStatus { Name = name, Code = code, Color = "#475569", IsSystem = true };
        _context.ReservationStatuses.Add(status);
        await _context.SaveChangesAsync();
        return status;
    }

    private async Task<Court> AddCourtAsync()
    {
        var city = new City { Name = "Mostar", PostalCode = "88000" };
        var facility = NewFacility(0);
        facility.City = city;
        var court = new Court
        {
            Name = "Teren 1", Capacity = 10, SlotDurationMinutes = 60, Price = 50m, SportsFacility = facility,
            Sport = new Sport { Name = "Fudbal" }, SurfaceType = new SurfaceType { Name = "Parket" },
            CourtType = new CourtType { Name = "Zatvoreni" },
        };
        _context.Courts.Add(court);
        await _context.SaveChangesAsync();
        return court;
    }

    // SQLite ne generiše rowversion, a EF ga ne šalje u INSERT, pa rezervacija ide direktnim SQL-om.
    private async Task<int> AddReservationAsync(Court court, ReservationStatus status)
    {
        var userId = await _context.Users.Select(user => user.Id).FirstAsync();
        var start = new DateTime(2027, 1, 10, 10, 0, 0, DateTimeKind.Utc);
        await _context.Database.ExecuteSqlInterpolatedAsync($"""
            INSERT INTO Reservations (ReservationNumber, StartUtc, EndUtc, Price, HoldExpiresUtc, HoldsSlot, RowVersion,
                UserId, CourtId, ReservationStatusId, CreatedAt)
            VALUES ('SR-0001', {start}, {start.AddHours(1)}, 50, {start}, 0, X'01', {userId}, {court.Id}, {status.Id}, {start})
            """);
        return await _context.Reservations.Select(reservation => reservation.Id).SingleAsync();
    }
}
