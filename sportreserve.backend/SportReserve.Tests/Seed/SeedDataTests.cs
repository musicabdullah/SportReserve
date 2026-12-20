using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;
using SportReserve.Tests.Database;

namespace SportReserve.Tests.Seed;

// Pravila se provjeravaju nad gotovim podacima, bez metoda koje su ih napravile.
public class SeedDataTests(SeedDataFixture fixture) : IClassFixture<SeedDataFixture>
{
    private static readonly byte[] PngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

    public static TheoryData<string> Moments => SeedDataFixture.MomentNames;

    [Fact]
    public void EveryTable_HasData()
    {
        using var context = TestDbContextFactory.Create();
        var tables = context.Model.GetEntityTypes().Select(entity => entity.ClrType.Name);
        var seeded = fixture.Regular.Entities.Select(entity => entity.GetType().Name).Distinct();

        Assert.Equal(tables.Order(StringComparer.Ordinal), seeded.Order(StringComparer.Ordinal));
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void Amounts_AreEnoughForEveryScreen(string moment)
    {
        var data = fixture.At(moment);

        Assert.True(data.Get<User>().Count >= 12);
        Assert.Contains(data.Get<User>(), user => !user.IsActive);
        Assert.Contains(data.Get<User>(), user => user.ProfileImage is not null);
        Assert.True(data.Get<City>().Count >= 6);
        Assert.True(data.Get<Sport>().Count >= 6);
        Assert.True(data.Get<SportsFacility>().Count >= 12);
        Assert.Single(data.Get<SportsFacility>(), facility => !facility.IsActive);
        Assert.True(data.Get<Court>().Count >= 30);
        Assert.Equal([30, 60, 90], data.Get<Court>().Select(court => court.SlotDurationMinutes).Distinct().Order());
        Assert.Equal(data.Get<SurfaceType>().Count, data.Get<Court>().Select(court => court.SurfaceType).Distinct().Count());
        Assert.All(data.Get<Court>(), court => Assert.NotEmpty(court.Schedules));
        Assert.True(data.Get<Reservation>().Count >= 200);
        Assert.True(data.Get<FacilityView>().Count >= 150);

        var today = DateOnly.FromDateTime(ToLocal(data.NowUtc));
        Assert.Contains(data.Get<CourtBlock>(), block => block.Date < today);
        Assert.Contains(data.Get<CourtBlock>(), block => block.Date > today);

        // Rezervacije pokrivaju pola godine unazad i naredne dvije sedmice.
        Assert.Contains(data.Get<Reservation>(), reservation => reservation.StartUtc < data.NowUtc.AddDays(-170));
        Assert.Contains(data.Get<Reservation>(), reservation => reservation.StartUtc > data.NowUtc.AddDays(10));
    }

    [Theory]
    [InlineData("desktop", AppRoles.Admin)]
    [InlineData("mobile", AppRoles.User)]
    public void ReviewAccounts_HaveExpectedRoleAndPassword(string username, string role)
    {
        var user = Assert.Single(fixture.Regular.Get<User>(), user => user.Username == username);

        Assert.True(user.IsActive);
        Assert.Equal(role, user.Role.Name);
        Assert.True(PasswordHasher.Verify("test", user.PasswordHash, user.PasswordSalt));
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void MobileUser_HasRichHistoryAndRoomForOneMoreReservation(string moment)
    {
        var data = fixture.At(moment);
        var reservations = data.Get<Reservation>().Where(reservation => reservation.User.Username == "mobile").ToList();

        Assert.True(reservations.Count >= 30);
        Assert.True(reservations.Select(reservation => reservation.Court.Sport).Distinct().Count() >= 4);
        Assert.True(reservations.Select(reservation => reservation.Court.SportsFacility.City).Distinct().Count() >= 3);
        Assert.Equal(2, reservations.Count(reservation => reservation.HoldsSlot && reservation.StartUtc > data.NowUtc));
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void ReservationsOnSameCourt_OverlapOnlyWhenEarlierOneWasCancelled(string moment)
    {
        var rebooked = 0;
        foreach (var court in fixture.At(moment).Get<Reservation>().GroupBy(reservation => reservation.Court))
        {
            var reservations = court.OrderBy(reservation => reservation.CreatedAt).ToList();
            for (var i = 0; i < reservations.Count; i++)
            {
                foreach (var later in reservations.Skip(i + 1)
                    .Where(later => reservations[i].StartUtc < later.EndUtc && later.StartUtc < reservations[i].EndUtc))
                {
                    Assert.Equal(ReservationStatusCodes.Cancelled, reservations[i].ReservationStatus.Code);
                    Assert.True(LastChange(reservations[i]).CreatedAt <= later.CreatedAt);
                    rebooked++;
                }
            }
        }

        Assert.True(rebooked >= 1, "Nijedan otkazani termin nije ponovo rezervisan.");
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void Reservations_FollowCourtScheduleAndAvoidBlocks(string moment)
    {
        var data = fixture.At(moment);
        var blocks = data.Get<CourtBlock>();

        Assert.All(data.Get<Reservation>(), reservation =>
        {
            var start = ToLocal(reservation.StartUtc);
            var end = ToLocal(reservation.EndUtc);
            var startTime = TimeOnly.FromDateTime(start);
            var endTime = TimeOnly.FromDateTime(end);

            Assert.Equal(reservation.Court.SlotDurationMinutes, (end - start).TotalMinutes);

            var schedule = Assert.Single(reservation.Court.Schedules, schedule =>
                schedule.DayOfWeek == start.DayOfWeek && schedule.StartTime <= startTime && endTime <= schedule.EndTime);
            Assert.Equal(0, (startTime - schedule.StartTime).TotalMinutes % reservation.Court.SlotDurationMinutes);

            Assert.DoesNotContain(blocks, block =>
                block.Court == reservation.Court && block.Date == DateOnly.FromDateTime(start)
                && block.StartTime < endTime && startTime < block.EndTime);
        });
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void UpcomingReservations_RespectLimitsAndActiveState(string moment)
    {
        var data = fixture.At(moment);
        var upcoming = data.Get<Reservation>()
            .Where(reservation => reservation.HoldsSlot && reservation.StartUtc > data.NowUtc)
            .ToList();

        Assert.True(upcoming.Count >= 15);
        Assert.All(upcoming.GroupBy(reservation => reservation.User), user => Assert.InRange(user.Count(), 1, 3));
        Assert.All(upcoming, reservation =>
        {
            Assert.True(reservation.User.IsActive);
            Assert.True(reservation.Court.IsActive);
            Assert.True(reservation.Court.SportsFacility.IsActive);
        });
        Assert.All(data.Get<Reservation>(), reservation =>
        {
            Assert.InRange(reservation.StartUtc - reservation.CreatedAt, TimeSpan.Zero, TimeSpan.FromDays(30));
            Assert.True(reservation.CreatedAt >= reservation.User.CreatedAt);
        });
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void Reservations_HaveValidStatusAndHistory(string moment)
    {
        var data = fixture.At(moment);

        Assert.All(data.Get<Reservation>(), reservation =>
        {
            var history = reservation.StatusHistory.ToList();
            Assert.Null(history[0].OldStatus);
            Assert.Equal(ReservationStatusCodes.Pending, history[0].NewStatus.Code);
            Assert.Equal(reservation.CreatedAt, history[0].CreatedAt);
            Assert.Same(reservation.ReservationStatus, history[^1].NewStatus);

            for (var i = 1; i < history.Count; i++)
            {
                Assert.Same(history[i - 1].NewStatus, history[i].OldStatus);
                Assert.True(history[i - 1].CreatedAt <= history[i].CreatedAt);
            }

            Assert.All(history, change => Assert.Equal(change.Actor == StatusChangeActor.System, change.ChangedByUser is null));

            if (reservation.ConfirmedAt is { } confirmedAt)
            {
                Assert.Equal(ReservationStatusCodes.Confirmed, history[1].NewStatus.Code);
                Assert.Equal(confirmedAt, history[1].CreatedAt);
                Assert.InRange(confirmedAt, reservation.CreatedAt, reservation.HoldExpiresUtc);
            }
            else
            {
                Assert.Equal(ReservationStatusCodes.Cancelled, reservation.ReservationStatus.Code);
                Assert.True(LastChange(reservation).CreatedAt >= reservation.HoldExpiresUtc);
            }

            Assert.Equal(reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed, reservation.HoldsSlot);
            Assert.Equal(reservation.CreatedAt.AddMinutes(data.HoldMinutes), reservation.HoldExpiresUtc);
            Assert.Equal(reservation.Court.Price, reservation.Price);
        });

        var codes = data.Get<Reservation>().Select(reservation => reservation.ReservationStatus.Code).ToHashSet();
        Assert.DoesNotContain(ReservationStatusCodes.Pending, codes);
        Assert.Subset(codes, new HashSet<string?>
        {
            ReservationStatusCodes.Confirmed, ReservationStatusCodes.Completed, ReservationStatusCodes.Cancelled, null,
        });
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void Reservations_EndAndCancellationMatchStatus(string moment)
    {
        var data = fixture.At(moment);
        var reservations = data.Get<Reservation>();

        Assert.Equal(2, reservations.Count(reservation => reservation.HoldsSlot && reservation.EndUtc <= data.NowUtc));

        Assert.All(reservations.SelectMany(reservation => reservation.StatusHistory), change =>
        {
            if (change.NewStatus.Code == ReservationStatusCodes.Completed)
            {
                Assert.True(change.CreatedAt >= change.Reservation.EndUtc);
            }
            else if (change.NewStatus.Code == ReservationStatusCodes.Cancelled && change.Actor == StatusChangeActor.User)
            {
                Assert.True(change.CreatedAt <= change.Reservation.StartUtc.AddHours(-2));
            }
            else if (change.NewStatus.Code == ReservationStatusCodes.Cancelled && change.Actor == StatusChangeActor.Admin)
            {
                Assert.True(change.CreatedAt < change.Reservation.StartUtc);
                Assert.True(change.CancellationReason is not null || change.Note is not null);
            }
        });
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void InactiveCourtsFacilitiesAndUsers_HaveOnlyEarlierReservations(string moment)
    {
        var reservations = fixture.At(moment).Get<Reservation>();
        var ofInactiveUsers = reservations.Where(reservation => !reservation.User.IsActive).ToList();

        Assert.NotEmpty(ofInactiveUsers);
        Assert.All(ofInactiveUsers, reservation =>
        {
            Assert.True(reservation.CreatedAt < reservation.User.ModifiedAt);
            Assert.False(reservation.HoldsSlot);
        });
        Assert.All(reservations.Where(reservation => !reservation.Court.IsActive), reservation =>
            Assert.True(reservation.EndUtc <= reservation.Court.ModifiedAt));
        Assert.All(reservations.Where(reservation => !reservation.Court.SportsFacility.IsActive), reservation =>
            Assert.True(reservation.EndUtc <= reservation.Court.SportsFacility.ModifiedAt));
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void ExpiredHoldsAndDeactivations_ArePresent(string moment)
    {
        var data = fixture.At(moment);
        var reservations = data.Get<Reservation>();

        var expired = reservations.Where(reservation => reservation.ConfirmedAt is null).ToList();
        Assert.Equal(4, expired.Count);
        Assert.All(expired, reservation =>
        {
            Assert.Equal(StatusChangeActor.System, LastChange(reservation).Actor);
            Assert.Equal("Rezervacija nije potvrđena na vrijeme", LastChange(reservation).Note);
        });

        Assert.All(data.Get<User>().Where(user => !user.IsActive), user =>
        {
            var cancelled = Assert.Single(reservations, reservation =>
                reservation.User == user && LastChange(reservation).Note == "Deaktivacija korisničkog računa");
            Assert.Equal(user.ModifiedAt, LastChange(cancelled).CreatedAt);
            Assert.Equal(StatusChangeActor.Admin, LastChange(cancelled).Actor);
            Assert.True(cancelled.StartUtc > user.ModifiedAt);
        });
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void AdminCancellationReason_FitsCourtType(string moment)
    {
        var weatherCancellations = fixture.At(moment).Get<ReservationStatusHistory>()
            .Where(change => change.CancellationReason?.Name == "Loši vremenski uslovi");

        Assert.All(weatherCancellations, change => Assert.Equal("Otvoreni", change.Reservation.Court.CourtType.Name));
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void Emails_MatchReservationChanges(string moment)
    {
        var data = fixture.At(moment);
        var emails = data.Get<EmailNotification>();

        var expected = data.Get<ReservationStatusHistory>()
            .Where(change => change.NewStatus.Code == ReservationStatusCodes.Confirmed
                || (change.NewStatus.Code == ReservationStatusCodes.Cancelled && change.OldStatus?.Code == ReservationStatusCodes.Confirmed))
            .Select(change => (change.Reservation.ReservationNumber,
                change.NewStatus.Code == ReservationStatusCodes.Confirmed ? EmailType.ReservationConfirmed : EmailType.ReservationCancelled));
        var actual = emails.Where(email => email.Reservation is not null)
            .Select(email => (email.Reservation!.ReservationNumber, email.Type));
        Assert.Equal(expected.Order(), actual.Order());

        Assert.Equal(data.Get<PasswordResetCode>().Count, emails.Count(email => email.Type == EmailType.PasswordReset));
        Assert.Equal(
            data.Get<User>().Count(user => !user.IsActive), emails.Count(email => email.Type == EmailType.AccountDeactivated));

        Assert.Contains(emails, email => email.Status == EmailStatus.Failed);
        Assert.All(emails, email =>
        {
            Assert.Equal(email.User.Email, email.RecipientEmail);
            Assert.Equal(email.Status == EmailStatus.Sent, email.SentAt is not null);
            Assert.Equal(email.Status == EmailStatus.Failed, email.Error is not null);
        });
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void NothingHappenedInFuture(string moment)
    {
        var data = fixture.At(moment);

        Assert.All(data.Entities, entity =>
        {
            Assert.InRange(entity.CreatedAt, data.NowUtc.AddYears(-1), data.NowUtc);
            Assert.True(entity.ModifiedAt is null || entity.ModifiedAt <= data.NowUtc);
        });
        Assert.All(data.Get<EmailNotification>(), email => Assert.True(email.SentAt is null || email.SentAt <= data.NowUtc));
        Assert.All(data.Get<PasswordResetCode>(), code => Assert.True(code.ExpiresUtc < data.NowUtc));
        Assert.All(data.Get<RevokedToken>(), token => Assert.True(token.ExpiresUtc < data.NowUtc));
    }

    [Theory]
    [MemberData(nameof(Moments))]
    public void UniqueColumns_HaveNoDuplicates(string moment)
    {
        var data = fixture.At(moment);

        AssertUnique(data.Get<User>().Select(user => user.Username));
        AssertUnique(data.Get<User>().Select(user => user.Email));
        AssertUnique(data.Get<Reservation>().Select(reservation => reservation.ReservationNumber));
        AssertUnique(data.Entities.OfType<ReferenceEntity>().Select(entity => $"{entity.GetType().Name}: {entity.Name}"));
        Assert.All(data.Get<Reservation>(), reservation => Assert.Matches(@"^R-\d{4}-\d{5}$", reservation.ReservationNumber));
    }

    [Fact]
    public void CourtSchedules_OnSameDayDoNotOverlap()
    {
        var days = fixture.Regular.Get<CourtSchedule>().GroupBy(schedule => (schedule.Court, schedule.DayOfWeek));

        Assert.All(days, day =>
        {
            var intervals = day.OrderBy(schedule => schedule.StartTime).ToList();
            Assert.All(intervals, interval => Assert.True(interval.StartTime < interval.EndTime));
            Assert.All(intervals.Zip(intervals.Skip(1)), pair => Assert.True(pair.First.EndTime <= pair.Second.StartTime));
        });
    }

    [Fact]
    public void ProfileImages_ArePng()
    {
        var withImage = fixture.Regular.Get<User>().Where(user => user.ProfileImage is not null).ToList();

        Assert.NotEmpty(withImage);
        Assert.All(withImage, user =>
        {
            Assert.Equal("image/png", user.ProfileImageContentType);
            Assert.Equal(PngSignature, user.ProfileImage!.Take(PngSignature.Length));
        });
    }

    [Fact]
    public void SameMoment_GivesSameData()
    {
        Assert.Equal(Describe(fixture.Regular), Describe(fixture.RegularAgain));

        static List<string> Describe(SeedSnapshot data) => data.Get<Reservation>()
            .Select(reservation =>
                $"{reservation.ReservationNumber} {reservation.User.Username} {reservation.Court.Name} {reservation.StartUtc:O} {reservation.ReservationStatus.Name}")
            .ToList();
    }

    private static ReservationStatusHistory LastChange(Reservation reservation) => reservation.StatusHistory.Last();

    private static DateTime ToLocal(DateTime utc) => TimeZoneInfo.ConvertTimeFromUtc(utc, SeedDataFixture.TimeZone);

    private static void AssertUnique(IEnumerable<string> values) =>
        Assert.Empty(values.GroupBy(value => value, StringComparer.OrdinalIgnoreCase).Where(group => group.Count() > 1).Select(group => group.Key));
}
