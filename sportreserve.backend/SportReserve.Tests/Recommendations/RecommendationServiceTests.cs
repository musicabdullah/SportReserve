using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Recommendations;
using SportReserve.Tests.Facilities;
using SportReserve.Tests.Reservations;

namespace SportReserve.Tests.Recommendations;

// Korisnik "mobile" nema grad u profilu. Objekat "SC Neretva" s terenom za tenis od 50 KM već postoji u
// ReservationTestContext; ostali tereni su 90 KM, pa ga ni signal cijene ne preporučuje.
public sealed class RecommendationServiceTests : IAsyncLifetime
{
    private ReservationTestContext _test = null!;
    private FacilityTestData _data = null!;
    private City _sarajevo = null!;
    private Sport _fudbal = null!;
    private int _number;

    public async Task InitializeAsync()
    {
        _test = await ReservationTestContext.CreateAsync();
        _data = new FacilityTestData(_test.Context);
        _sarajevo = await _data.CityAsync("Sarajevo");
        _fudbal = await _data.SportAsync("Mali fudbal");
    }

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task HiddenFacilities_AreNotRecommended()
    {
        var visible = await CourtAsync("Vidljiv", _sarajevo);
        var inactive = await CourtAsync("Neaktivan", _sarajevo, isActive: false);
        var inInactiveCity = await CourtAsync("U neaktivnom gradu", await _data.CityAsync("Tuzla", isActive: false));
        var withoutActiveCourt = await CourtAsync("Bez aktivnog terena", _sarajevo, isCourtActive: false);
        foreach (var court in new[] { visible, inactive, inInactiveCity, withoutActiveCourt })
        {
            await ReserveAsync(court, _test.OtherUserId);
        }

        Assert.Equal(["Vidljiv"], Names(await GetAsync()));
    }

    [Fact]
    public async Task ReservationHistory_GivesFacilityCardWithReasons()
    {
        await ReserveAsync(await CourtAsync("Igrano", _sarajevo), _test.UserId);
        await CourtAsync("Novo", _sarajevo);

        var recommendations = await GetAsync();

        Assert.Equal(["Igrano", "Novo"], Names(recommendations));
        Assert.Equal(["Igraš: Mali fudbal", "Tvoje rezervacije u gradu: Sarajevo"], recommendations[1].Reasons);
        Assert.Equal("Sarajevo", recommendations[1].Facility.CityName);
        Assert.Equal(1, recommendations[1].Facility.CourtCount);
        Assert.Equal(90m, recommendations[1].Facility.MinPrice);
    }

    [Fact]
    public async Task AveragePrice_IsReadFromReservations()
    {
        // Prosjek je (20 + 80) / 2 = 50 KM, a toliko košta teren u objektu "SC Neretva" (drugi sport i grad).
        // Tereni od 90 KM su predaleko od prosjeka, pa "Skupo" ostaje samo sa sportom i gradom.
        var played = await CourtAsync("Igrano", _sarajevo);
        await CourtAsync("Skupo", _sarajevo);
        await ReserveAsync(played, _test.UserId, daysAgo: 40, price: 20m);
        await ReserveAsync(played, _test.UserId, daysAgo: 41, price: 80m);

        var recommendations = await GetAsync();

        Assert.Equal(["Cijena blizu tvog prosjeka"], Reasons(recommendations, "SC Neretva"));
        Assert.DoesNotContain("Cijena blizu tvog prosjeka", Reasons(recommendations, "Skupo"));
    }

    [Fact]
    public async Task OftenUsedFacility_IsBelowNewOne()
    {
        // Bez umanjenja bi redoslijed bio po nazivu: isti sport, grad i cijena, a rezervacije su starije od perioda popularnosti.
        var often = await CourtAsync("A često", _sarajevo);
        await CourtAsync("B novo", _sarajevo);
        for (var i = 0; i < RecommendationRules.ReservationsForFullPenalty; i++)
        {
            await ReserveAsync(often, _test.UserId, daysAgo: 40 + i);
        }

        Assert.Equal(["B novo", "A često"], Names(await GetAsync()));
    }

    [Fact]
    public async Task ProfileCity_IsUsedWithoutHistory()
    {
        await CourtAsync("Novo", _sarajevo);
        await _test.Context.Users.Where(user => user.Id == _test.UserId)
            .ExecuteUpdateAsync(user => user.SetProperty(entity => entity.CityId, _sarajevo.Id));

        var recommendation = Assert.Single(await GetAsync());

        Assert.Equal(["U tvom gradu: Sarajevo"], recommendation.Reasons);
    }

    [Fact]
    public async Task CancelledAndNeverConfirmedReservations_AreNotSignals_ButAdditionalStatusIs()
    {
        var court = await CourtAsync("Igrano", _sarajevo);
        await ReserveAsync(court, _test.UserId, _test.Statuses[ReservationStatusCodes.Cancelled]);
        await ReserveAsync(court, _test.UserId, _test.Statuses[ReservationStatusCodes.Pending], isConfirmed: false);
        Assert.Empty(await GetAsync());

        // Dodatni status nema Code, pa ga uslov "nije otkazana" ne smije izbaciti.
        await ReserveAsync(court, _test.UserId, _test.NoShow);

        Assert.Equal(["Igrano"], Names(await GetAsync()));
    }

    [Fact]
    public async Task Popularity_IgnoresReservationsConfirmedBeforePeriod()
    {
        await ReserveAsync(await CourtAsync("Staro", _sarajevo), _test.OtherUserId, daysAgo: 31);
        await ReserveAsync(await CourtAsync("Popularno", _sarajevo), _test.OtherUserId, daysAgo: 29);

        var recommendation = Assert.Single(await GetAsync());

        Assert.Equal("Popularno", recommendation.Facility.Name);
        Assert.Equal(["Rezervacija u zadnjih 30 dana: 1"], recommendation.Reasons);
    }

    [Fact]
    public async Task Views_CountOnlyOwnFromPeriod()
    {
        await ViewAsync(await CourtAsync("Moj pregled", _sarajevo), _test.UserId, daysAgo: 29);
        await ViewAsync(await CourtAsync("Stari pregled", _sarajevo), _test.UserId, daysAgo: 31);
        await ViewAsync(await CourtAsync("Tuđi pregled", _sarajevo), _test.OtherUserId, daysAgo: 1);

        var recommendation = Assert.Single(await GetAsync());

        Assert.Equal("Moj pregled", recommendation.Facility.Name);
        Assert.Equal(["Nedavno pregledano"], recommendation.Reasons);
    }

    [Fact]
    public async Task Take_LimitsResult_AndRecommendingIsNotAView()
    {
        foreach (var name in new[] { "A", "B", "C" })
        {
            await ReserveAsync(await CourtAsync(name, _sarajevo), _test.OtherUserId);
        }

        Assert.Equal(["A", "B"], Names(await GetAsync(take: 2)));
        Assert.False(await _test.Context.FacilityViews.AnyAsync());
    }

    private static IEnumerable<string> Names(IEnumerable<RecommendationResponse> recommendations) =>
        recommendations.Select(recommendation => recommendation.Facility.Name);

    private static IReadOnlyList<string> Reasons(IEnumerable<RecommendationResponse> recommendations, string facilityName) =>
        recommendations.Single(recommendation => recommendation.Facility.Name == facilityName).Reasons;

    private Task<IReadOnlyList<RecommendationResponse>> GetAsync(int take = RecommendationRules.DefaultTake) =>
        new RecommendationService(_test.Context, _test.CurrentUser)
            .GetAsync(new RecommendationSearchObject { Take = take }, CancellationToken.None);

    // Podloga i tip su isti kao kod postojećeg terena, jer im je naziv u šifarniku jedinstven.
    private async Task<Court> CourtAsync(string facilityName, City city, bool isActive = true, bool isCourtActive = true)
    {
        var facility = await _data.FacilityAsync(facilityName, city, isActive);
        var court = new Court
        {
            Name = "Teren 1", Capacity = 10, SlotDurationMinutes = 60, Price = 90m, IsActive = isCourtActive,
            SportsFacilityId = facility.Id, SportId = _fudbal.Id,
            SurfaceTypeId = _test.Court.SurfaceTypeId, CourtTypeId = _test.Court.CourtTypeId,
        };
        _test.Context.Courts.Add(court);
        await _test.Context.SaveChangesAsync();
        return court;
    }

    private async Task ReserveAsync(
        Court court, int userId, ReservationStatus? status = null, int daysAgo = 1, bool isConfirmed = true, decimal? price = null)
    {
        var startUtc = DateTime.UtcNow.AddDays(-daysAgo).AddHours(1);
        await using var context = _test.Fresh();
        context.Reservations.Add(new Reservation
        {
            ReservationNumber = $"P-{++_number:00000}",
            UserId = userId,
            CourtId = court.Id,
            StartUtc = startUtc,
            EndUtc = startUtc.AddHours(1),
            Price = price ?? court.Price,
            HoldExpiresUtc = startUtc,
            ConfirmedAt = isConfirmed ? DateTime.UtcNow.AddDays(-daysAgo) : null,
            ReservationStatusId = (status ?? _test.Statuses[ReservationStatusCodes.Completed]).Id,
        });
        await context.SaveChangesAsync();
    }

    // Vrijeme pregleda upisuje AuditInterceptor, pa se stariji pregled dobije naknadnom izmjenom.
    private async Task ViewAsync(Court court, int userId, int daysAgo)
    {
        await using var context = _test.Fresh();
        var view = new FacilityView { UserId = userId, SportsFacilityId = court.SportsFacilityId };
        context.FacilityViews.Add(view);
        await context.SaveChangesAsync();
        await context.FacilityViews.Where(entity => entity.Id == view.Id)
            .ExecuteUpdateAsync(entity => entity.SetProperty(item => item.CreatedAt, DateTime.UtcNow.AddDays(-daysAgo)));
    }
}
