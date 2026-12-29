using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Reservations;

namespace SportReserve.Tests.Reports;

public sealed class ReportServiceTests : IAsyncLifetime
{
    private static readonly DateOnly From = new(2026, 3, 1);
    private static readonly DateOnly To = new(2026, 3, 31);
    private static readonly DateOnly Day = new(2026, 3, 5);

    private ReservationTestContext _test = null!;

    public async Task InitializeAsync() => _test = await ReservationTestContext.CreateAsync();

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task BySport_CountsCancellationsAndShares_WithTotals()
    {
        var football = await AddCourtAsync("Arena Centar", "Mali fudbal");
        await AddAsync(ReservationStatusCodes.Completed, Day, 17);
        await AddAsync(ReservationStatusCodes.Confirmed, Day, 18);
        await AddAsync(ReservationStatusCodes.Cancelled, Day, 19);
        await AddAsync(ReservationStatusCodes.Completed, Day, 18, football.Id);

        var report = await BySportAsync();

        Assert.Equal(
            [
                new SportReservationsResponse("Tenis", 3, 2, 1, 33.3m, 75m),
                new SportReservationsResponse("Mali fudbal", 1, 1, 0, 0m, 25m),
            ],
            report.Rows);
        Assert.Equal((4, 3, 1, 25m), (report.TotalCount, report.ActiveCount, report.CancelledCount, report.CancelledPercentage));
        Assert.Equal(report.TotalCount, report.Rows.Sum(row => row.TotalCount));
        Assert.Equal(report.ActiveCount, report.Rows.Sum(row => row.ActiveCount));
        Assert.Equal(report.CancelledCount, report.Rows.Sum(row => row.CancelledCount));
    }

    // Udio svakog od tri sporta je 33,3, a procenat zbirnog reda se računa iz brojeva, ne iz zaokruženih redova.
    [Fact]
    public async Task BySport_TotalPercentage_IsNotSumOfRoundedRows()
    {
        var football = await AddCourtAsync("Arena Centar", "Mali fudbal");
        var padel = await AddCourtAsync("Padel klub", "Padel");
        await AddAsync(ReservationStatusCodes.Cancelled, Day, 18);
        await AddAsync(ReservationStatusCodes.Cancelled, Day, 18, football.Id);
        await AddAsync(ReservationStatusCodes.Completed, Day, 18, padel.Id);

        var report = await BySportAsync();

        Assert.Equal(["Mali fudbal", "Padel", "Tenis"], report.Rows.Select(row => row.SportName));
        Assert.All(report.Rows, row => Assert.Equal(33.3m, row.SharePercentage));
        Assert.Equal(66.7m, report.CancelledPercentage);
    }

    [Fact]
    public async Task AdditionalStatus_IsNotCancelled_AndCountsOnlyWhenMarked()
    {
        var reservation = await AddAsync(ReservationStatusCodes.Completed, Day, 18);
        await using (var context = _test.Fresh())
        {
            await context.Reservations.Where(entity => entity.Id == reservation.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(entity => entity.ReservationStatusId, _test.NoShow.Id));
        }

        var bySport = await BySportAsync();
        Assert.Equal((1, 1, 0), (bySport.TotalCount, bySport.ActiveCount, bySport.CancelledCount));
        Assert.Empty((await ByFacilityAsync()).Rows);

        await using (var context = _test.Fresh())
        {
            await context.ReservationStatuses.Where(status => status.Id == _test.NoShow.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(status => status.CountsTowardsValue, true));
        }

        Assert.Equal(1, (await ByFacilityAsync()).ReservationCount);
    }

    // Oba zbira imaju dvije decimale: SQLite (samo u testovima) poredi iznose po formatu brojeva računara, pa 200.0 i 100.01 poreda pogrešno.
    [Fact]
    public async Task ByFacility_SumsStoredPrices_WithoutCancelled()
    {
        var arena = await AddCourtAsync("Arena Centar", "Mali fudbal", city: "Sarajevo");
        await AddAsync(ReservationStatusCodes.Completed, Day, 17, price: 33.33m);
        await AddAsync(ReservationStatusCodes.Confirmed, Day, 18, price: 33.33m);
        await AddAsync(ReservationStatusCodes.Completed, Day, 19, price: 33.35m);
        await AddAsync(ReservationStatusCodes.Cancelled, Day, 20, price: 500m);
        await AddAsync(ReservationStatusCodes.Completed, Day, 18, arena.Id, price: 200.01m);

        // Nova cijena terena ne mijenja vrijednost postojećih rezervacija.
        await using (var context = _test.Fresh())
        {
            await context.Courts.ExecuteUpdateAsync(setters => setters.SetProperty(court => court.Price, 999m));
        }

        var report = await ByFacilityAsync();

        Assert.Equal(
            [
                new FacilityValueResponse("Arena Centar", "Sarajevo", 1, 200.01m, 200.01m, 66.7m),
                new FacilityValueResponse("SC Neretva", "Mostar", 3, 100.01m, 33.34m, 33.3m),
            ],
            report.Rows);
        Assert.Equal((4, 300.02m, 75.01m), (report.ReservationCount, report.TotalValue, report.AverageValue));
        Assert.Equal(report.ReservationCount, report.Rows.Sum(row => row.ReservationCount));
        Assert.Equal(report.TotalValue, report.Rows.Sum(row => row.TotalValue));
    }

    [Fact]
    public async Task ByFacility_FreeReservations_HaveZeroShare()
    {
        await AddAsync(ReservationStatusCodes.Completed, Day, 18, price: 0m);

        var row = Assert.Single((await ByFacilityAsync()).Rows);

        Assert.Equal((1, 0m, 0m, 0m), (row.ReservationCount, row.TotalValue, row.AverageValue, row.SharePercentage));
    }

    [Fact]
    public async Task ByFacility_SameName_StaysSeparate()
    {
        var other = await AddCourtAsync("SC Neretva", "Mali fudbal");
        await AddAsync(ReservationStatusCodes.Completed, Day, 18);
        await AddAsync(ReservationStatusCodes.Completed, Day, 18, other.Id);

        Assert.Equal(2, (await ByFacilityAsync()).Rows.Count);
    }

    [Fact]
    public async Task NeverConfirmedReservations_AreNotCounted()
    {
        await AddAsync(ReservationStatusCodes.Pending, Day, 18, confirmed: false);
        await AddAsync(ReservationStatusCodes.Cancelled, Day, 19, confirmed: false);

        var bySport = await BySportAsync();
        var byFacility = await ByFacilityAsync();

        Assert.Empty(bySport.Rows);
        Assert.Equal((0, 0, 0, 0m), (bySport.TotalCount, bySport.ActiveCount, bySport.CancelledCount, bySport.CancelledPercentage));
        Assert.Empty(byFacility.Rows);
        Assert.Equal((0, 0m, 0m), (byFacility.ReservationCount, byFacility.TotalValue, byFacility.AverageValue));
    }

    [Fact]
    public async Task City_FiltersByFacilityCity()
    {
        var sarajevo = await AddCourtAsync("Arena Centar", "Mali fudbal", city: "Sarajevo");
        await AddAsync(ReservationStatusCodes.Completed, Day, 18);
        await AddAsync(ReservationStatusCodes.Completed, Day, 18, sarajevo.Id);
        var cityId = sarajevo.SportsFacility.CityId;

        Assert.Equal("Mali fudbal", Assert.Single((await BySportAsync(cityId)).Rows).SportName);
        Assert.Equal("Arena Centar", Assert.Single((await ByFacilityAsync(cityId)).Rows).FacilityName);
        Assert.Empty((await BySportAsync(int.MaxValue)).Rows);
        Assert.Empty((await ByFacilityAsync(int.MaxValue)).Rows);
    }

    [Fact]
    public async Task Period_IncludesBothLocalDays()
    {
        await AddAsync(ReservationStatusCodes.Completed, From.AddDays(-1), 23);
        await AddAsync(ReservationStatusCodes.Completed, From, 0);
        await AddAsync(ReservationStatusCodes.Completed, To, 23);
        await AddAsync(ReservationStatusCodes.Completed, To.AddDays(1), 0);

        Assert.Equal(2, (await BySportAsync()).TotalCount);
        Assert.Equal(2, (await ByFacilityAsync()).ReservationCount);
    }

    private Task<ReservationsBySportReportResponse> BySportAsync(int? cityId = null) =>
        _test.ReportService().GetReservationsBySportAsync(Search(cityId), CancellationToken.None);

    private Task<ValueByFacilityReportResponse> ByFacilityAsync(int? cityId = null) =>
        _test.ReportService().GetValueByFacilityAsync(Search(cityId), CancellationToken.None);

    private static ReportSearchObject Search(int? cityId) => new() { DateFrom = From, DateTo = To, CityId = cityId };

    private async Task<Reservation> AddAsync(
        string statusCode, DateOnly date, int hour, int? courtId = null, bool confirmed = true, decimal price = 50m)
    {
        var reservation = await _test.AddReservationAsync(
            _test.UserId, statusCode, ReservationTestContext.LocalToUtc(date, hour), confirmed, price: price);
        if (courtId.HasValue)
        {
            await using var context = _test.Fresh();
            await context.Reservations.Where(entity => entity.Id == reservation.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(entity => entity.CourtId, courtId.Value));
        }

        return reservation;
    }

    // Novi objekat s jednim terenom drugog sporta; bez grada je u istom gradu kao postojeći.
    private async Task<Court> AddCourtAsync(string facilityName, string sportName, string? city = null)
    {
        await using var context = _test.Fresh();
        var existing = await context.Courts.Include(court => court.SportsFacility.City).SingleAsync(court => court.Id == _test.Court.Id);
        var added = new Court
        {
            Name = "Teren 2",
            Capacity = 10,
            SlotDurationMinutes = 60,
            Price = 50m,
            Sport = new Sport { Name = sportName },
            SurfaceTypeId = existing.SurfaceTypeId,
            CourtTypeId = existing.CourtTypeId,
            SportsFacility = new SportsFacility
            {
                Name = facilityName,
                Address = "Ulica 2",
                Phone = "036 000 000",
                WorkingHours = "08-22",
                City = city is null ? existing.SportsFacility.City : new City { Name = city, PostalCode = "71000" },
            },
        };
        context.Courts.Add(added);
        await context.SaveChangesAsync();
        return added;
    }
}
