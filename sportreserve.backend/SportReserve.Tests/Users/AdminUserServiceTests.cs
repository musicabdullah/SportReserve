using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;
using SportReserve.Tests.Reservations;

namespace SportReserve.Tests.Users;

public sealed class AdminUserServiceTests : IAsyncLifetime
{
    private ReservationTestContext _test = null!;
    private AdminUserService _service = null!;

    public async Task InitializeAsync()
    {
        _test = await ReservationTestContext.CreateAsync();
        _test.CurrentUser.UserId = _test.AdminId;
        _service = _test.AdminUserService();
    }

    public async Task DisposeAsync() => await _test.DisposeAsync();

    [Fact]
    public async Task Deactivate_CancelsOnlyUpcomingActiveReservationsOfThatUser()
    {
        var now = DateTime.UtcNow;
        var confirmed = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, now.AddDays(1));
        var pending = await _test.AddReservationAsync(
            _test.UserId, ReservationStatusCodes.Pending, now.AddDays(2), confirmed: false, holdExpiresUtc: now.AddMinutes(5));
        var untouched = new[]
        {
            await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, now.AddMinutes(-30)),
            await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, now.AddDays(-3)),
            await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, now.AddDays(3)),
            await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Confirmed, now.AddDays(4)),
        };
        Assert.Equal(2, (await _service.GetByIdAsync(_test.UserId, CancellationToken.None)).UpcomingReservationCount);

        var details = await _service.DeactivateAsync(_test.UserId, CancellationToken.None);

        Assert.False(details.IsActive);
        Assert.Equal(0, details.UpcomingReservationCount);
        await using var context = _test.Fresh();
        foreach (var id in new[] { confirmed.Id, pending.Id })
        {
            var reservation = await context.Reservations
                .Include(entity => entity.ReservationStatus)
                .Include(entity => entity.StatusHistory)
                .SingleAsync(entity => entity.Id == id);
            Assert.Equal(ReservationStatusCodes.Cancelled, reservation.ReservationStatus.Code);
            Assert.False(reservation.HoldsSlot);
            var entry = Assert.Single(reservation.StatusHistory);
            Assert.Equal(StatusChangeActor.Admin, entry.Actor);
            Assert.Equal(_test.AdminId, entry.ChangedByUserId);
            Assert.Equal(ReservationNotes.AccountDeactivated, entry.Note);
        }

        foreach (var expected in untouched)
        {
            var actual = await context.Reservations.Include(entity => entity.StatusHistory).SingleAsync(entity => entity.Id == expected.Id);
            Assert.Equal(expected.ReservationStatusId, actual.ReservationStatusId);
            Assert.Equal(expected.HoldsSlot, actual.HoldsSlot);
            Assert.Empty(actual.StatusHistory);
        }

        var message = Assert.Single(_test.Publisher.Messages);
        Assert.Equal(EmailType.AccountDeactivated, message.Type);
        Assert.Equal(_test.UserId, message.UserId);
        Assert.Null(message.ReservationId);
    }

    [Fact]
    public async Task Deactivate_Twice_IsRejectedWithoutSecondEmail()
    {
        await _service.DeactivateAsync(_test.UserId, CancellationToken.None);

        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => _service.DeactivateAsync(_test.UserId, CancellationToken.None));

        Assert.Equal("Račun je već deaktiviran.", exception.Message);
        Assert.Single(_test.Publisher.Messages);
    }

    [Fact]
    public async Task Administrator_AndUnknownUser_AreNotFound()
    {
        foreach (var id in new[] { _test.AdminId, 999 })
        {
            await Assert.ThrowsAsync<NotFoundException>(() => _service.GetByIdAsync(id, CancellationToken.None));
            await Assert.ThrowsAsync<NotFoundException>(() => _service.DeactivateAsync(id, CancellationToken.None));
            await Assert.ThrowsAsync<NotFoundException>(() => _service.ActivateAsync(id, CancellationToken.None));
        }

        await using var context = _test.Fresh();
        Assert.True(await context.Users.Where(user => user.Id == _test.AdminId).Select(user => user.IsActive).SingleAsync());
    }

    [Fact]
    public async Task Activate_RestoresAccessButNotReservations()
    {
        var reservation = await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Confirmed, DateTime.UtcNow.AddDays(1));
        await _service.DeactivateAsync(_test.UserId, CancellationToken.None);

        var details = await _service.ActivateAsync(_test.UserId, CancellationToken.None);

        Assert.True(details.IsActive);
        await using var context = _test.Fresh();
        Assert.False(await context.Reservations.Where(entity => entity.Id == reservation.Id).Select(entity => entity.HoldsSlot).SingleAsync());
        Assert.Single(_test.Publisher.Messages);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => _service.ActivateAsync(_test.UserId, CancellationToken.None));
        Assert.Equal("Račun je već aktivan.", exception.Message);
    }

    // Zahtjev je prošao provjeru tokena, a račun je deaktiviran prije nego što je došao na red.
    [Fact]
    public async Task Hold_AfterDeactivation_IsForbidden()
    {
        await _service.DeactivateAsync(_test.UserId, CancellationToken.None);
        _test.CurrentUser.UserId = _test.UserId;

        await Assert.ThrowsAsync<ForbiddenException>(() => _test.ReservationService().HoldAsync(
            new ReservationHoldRequest
            {
                CourtId = _test.Court.Id,
                StartUtc = ReservationTestContext.LocalToUtc(ReservationTestContext.Today.AddDays(1), 10),
            },
            CancellationToken.None));

        await using var context = _test.Fresh();
        Assert.False(await context.Reservations.AnyAsync());
    }

    [Fact]
    public async Task Details_CountsOnlyReservationsThatWereConfirmed()
    {
        var now = DateTime.UtcNow;
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, now.AddDays(-3));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Completed, now.AddDays(-4));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, now.AddDays(-5));
        await _test.AddReservationAsync(_test.UserId, ReservationStatusCodes.Cancelled, now.AddDays(-6), confirmed: false);
        await _test.AddReservationAsync(_test.OtherUserId, ReservationStatusCodes.Completed, now.AddDays(-7));

        var details = await _service.GetByIdAsync(_test.UserId, CancellationToken.None);

        Assert.Equal(
            [(ReservationStatusCodes.Cancelled, 1), (ReservationStatusCodes.Completed, 2)],
            details.ReservationCounts.Select(count => (count.StatusName, count.Count)));
    }

    [Fact]
    public async Task List_FiltersByTextCityAndStatus_WithoutAdministrators()
    {
        int cityId;
        await using (var context = _test.Fresh())
        {
            var user = await context.Users.SingleAsync(entity => entity.Id == _test.UserId);
            user.FirstName = "Amra";
            user.LastName = "Hodžić";
            user.City = await context.Set<City>().FirstAsync();
            await context.SaveChangesAsync();
            cityId = user.City.Id;
        }

        var all = await _service.GetPagedAsync(new UserSearchObject(), CancellationToken.None);

        Assert.Equal(3, all.TotalCount);
        Assert.DoesNotContain(all.Items, user => user.Id == _test.AdminId);
        Assert.Equal([_test.UserId], await IdsAsync(new UserSearchObject { Fts = " Amra Hod " }));
        Assert.Equal([_test.OtherUserId], await IdsAsync(new UserSearchObject { Fts = "drugi@" }));
        Assert.Equal([_test.UserId], await IdsAsync(new UserSearchObject { CityId = cityId }));
        var inactive = await _service.GetPagedAsync(new UserSearchObject { IsActive = false }, CancellationToken.None);
        Assert.Equal("neaktivan@example.com", Assert.Single(inactive.Items).Email);
        var firstPage = await _service.GetPagedAsync(new UserSearchObject { PageSize = 1 }, CancellationToken.None);
        Assert.Equal((1, 3), (firstPage.Items.Count, firstPage.TotalCount));
    }

    private async Task<int[]> IdsAsync(UserSearchObject search) =>
        [.. (await _service.GetPagedAsync(search, CancellationToken.None)).Items.Select(user => user.Id)];
}
