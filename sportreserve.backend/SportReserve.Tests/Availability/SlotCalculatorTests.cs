using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Services.Availability;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Tests.Availability;

public class SlotCalculatorTests
{
    private static readonly TimeZoneInfo Sarajevo = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    private static readonly DateOnly Date = new(2027, 7, 14);

    // Dan prije testiranog datuma, pa nijedan termin nije prošao.
    private static readonly DateTime DayBefore = new(2027, 7, 13, 10, 0, 0, DateTimeKind.Utc);

    [Theory]
    [InlineData(30, new[] { "08:00", "08:30", "09:00", "09:30", "10:00", "10:30", "11:00", "11:30" })]
    [InlineData(60, new[] { "08:00", "09:00", "10:00", "11:00" })]
    [InlineData(90, new[] { "08:00", "09:30" })]
    public void Slots_FollowCourtDuration_AndLastOneMustFitInterval(int duration, string[] expectedStarts)
    {
        var court = Court(duration, ("08:00", "12:00"));

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, DayBefore);

        Assert.Equal(expectedStarts, slots.Select(slot => LocalTime(slot.StartUtc)));
        Assert.All(slots, slot => Assert.Equal(TimeSpan.FromMinutes(duration), slot.EndUtc - slot.StartUtc));
    }

    [Fact]
    public void IntervalNotDivisibleByDuration_EndsWithLastWholeSlot()
    {
        var court = Court(60, ("08:00", "11:30"));

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, DayBefore);

        Assert.Equal(["08:00", "09:00", "10:00"], slots.Select(slot => LocalTime(slot.StartUtc)));
        Assert.Equal("11:00", LocalTime(slots[^1].EndUtc));
    }

    [Fact]
    public void TwoIntervalsOnSameDay_GiveSlotsFromBothInTimeOrder()
    {
        var court = Court(60, ("16:00", "18:00"), ("08:00", "10:00"));

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, DayBefore);

        Assert.Equal(["08:00", "09:00", "16:00", "17:00"], slots.Select(slot => LocalTime(slot.StartUtc)));
    }

    [Fact]
    public void IntervalOfOtherWeekday_IsIgnored()
    {
        var court = Court(60, ("08:00", "10:00"));
        court.Schedules.Add(new CourtSchedule
        {
            DayOfWeek = Date.AddDays(1).DayOfWeek,
            StartTime = new TimeOnly(12, 0),
            EndTime = new TimeOnly(14, 0),
        });

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, DayBefore);

        Assert.Equal(["08:00", "09:00"], slots.Select(slot => LocalTime(slot.StartUtc)));
    }

    [Fact]
    public void BlockOverPartOfSlot_BlocksWholeSlot_AndTouchingBlockDoesNot()
    {
        var court = Court(60, ("08:00", "13:00"));
        CourtBlock[] blocks = [Block(Date, "09:30", "10:00"), Block(Date, "12:00", "13:00"), Block(Date.AddDays(1), "08:00", "09:00")];

        var slots = SlotCalculator.GetSlots(court, Date, blocks, [], Sarajevo, DayBefore);

        Assert.Equal(
            [SlotStatus.Free, SlotStatus.Blocked, SlotStatus.Free, SlotStatus.Free, SlotStatus.Blocked],
            slots.Select(slot => slot.Status));
    }

    [Fact]
    public void PendingReservation_IsBooked_AndCancelledOneIsFree()
    {
        var court = Court(60, ("08:00", "10:00"));
        Reservation[] reservations =
        [
            Reservation(Date, "08:00", "09:00", holdsSlot: true),
            Reservation(Date, "09:00", "10:00", holdsSlot: false),
        ];

        var slots = SlotCalculator.GetSlots(court, Date, [], reservations, Sarajevo, DayBefore);

        Assert.Equal([SlotStatus.Booked, SlotStatus.Free], slots.Select(slot => slot.Status));
    }

    [Fact]
    public void ReservationOfDifferentLength_BooksEverySlotItTouches()
    {
        var court = Court(60, ("08:00", "11:00"));
        Reservation[] reservations = [Reservation(Date, "08:30", "10:00", holdsSlot: true)];

        var slots = SlotCalculator.GetSlots(court, Date, [], reservations, Sarajevo, DayBefore);

        Assert.Equal([SlotStatus.Booked, SlotStatus.Booked, SlotStatus.Free], slots.Select(slot => slot.Status));
    }

    [Fact]
    public void BlockAndReservationOnSameSlot_ShowBlocked()
    {
        var court = Court(60, ("08:00", "09:00"));

        var slots = SlotCalculator.GetSlots(
            court, Date, [Block(Date, "08:00", "09:00")], [Reservation(Date, "08:00", "09:00", holdsSlot: true)], Sarajevo, DayBefore);

        Assert.Equal(SlotStatus.Blocked, Assert.Single(slots).Status);
    }

    [Fact]
    public void PastSlotsToday_AreNotReturned()
    {
        var court = Court(60, ("08:00", "12:00"));
        var now = ToUtc(Date, "10:15");

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, now);

        Assert.Equal(["11:00"], slots.Select(slot => LocalTime(slot.StartUtc)));
    }

    [Fact]
    public void SlotStartingNow_IsNotReturned()
    {
        var court = Court(60, ("08:00", "10:00"));

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, ToUtc(Date, "09:00"));

        Assert.Empty(slots);
    }

    [Fact]
    public void SpringForwardDay_SkipsSlotsTouchingMissingHour()
    {
        var date = new DateOnly(2027, 3, 28);
        var court = Court(60, date, ("00:00", "05:00"));

        var slots = SlotCalculator.GetSlots(court, date, [], [], Sarajevo, new DateTime(2027, 3, 27, 10, 0, 0, DateTimeKind.Utc));

        Assert.Equal(["00:00", "03:00", "04:00"], slots.Select(slot => LocalTime(slot.StartUtc)));
        Assert.All(slots, slot => Assert.Equal(TimeSpan.FromHours(1), slot.EndUtc - slot.StartUtc));
    }

    [Fact]
    public void FallBackDay_SkipsSlotThatWouldLastTwoHours_AndSlotsDoNotOverlap()
    {
        var date = new DateOnly(2027, 10, 31);
        var court = Court(60, date, ("00:00", "05:00"));

        var slots = SlotCalculator.GetSlots(court, date, [], [], Sarajevo, new DateTime(2027, 10, 30, 10, 0, 0, DateTimeKind.Utc));

        Assert.Equal(
            [
                new DateTime(2027, 10, 30, 22, 0, 0, DateTimeKind.Utc),
                new DateTime(2027, 10, 31, 1, 0, 0, DateTimeKind.Utc),
                new DateTime(2027, 10, 31, 2, 0, 0, DateTimeKind.Utc),
                new DateTime(2027, 10, 31, 3, 0, 0, DateTimeKind.Utc),
            ],
            slots.Select(slot => slot.StartUtc));
        Assert.All(slots, slot => Assert.Equal(TimeSpan.FromHours(1), slot.EndUtc - slot.StartUtc));
        Assert.All(slots.Zip(slots.Skip(1)), pair => Assert.True(pair.First.EndUtc <= pair.Second.StartUtc));
    }

    [Theory]
    [InlineData(false, true, true)]
    [InlineData(true, false, true)]
    [InlineData(true, true, false)]
    public void InactiveCourtFacilityOrCity_HasNoSlots(bool courtActive, bool facilityActive, bool cityActive)
    {
        var court = Court(60, ("08:00", "12:00"));
        court.IsActive = courtActive;
        court.SportsFacility.IsActive = facilityActive;
        court.SportsFacility.City.IsActive = cityActive;

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, DayBefore);

        Assert.Empty(slots);
    }

    [Fact]
    public void EverySlot_HasCourtPrice_AndUtcKind()
    {
        var court = Court(60, ("08:00", "10:00"));
        court.Price = 45.50m;

        var slots = SlotCalculator.GetSlots(court, Date, [], [], Sarajevo, DayBefore);

        Assert.All(slots, slot =>
        {
            Assert.Equal(45.50m, slot.Price);
            Assert.Equal(DateTimeKind.Utc, slot.StartUtc.Kind);
        });
    }

    [Theory]
    [InlineData(0)]
    [InlineData(30)]
    public void Date_FromTodayToThirtyDaysAhead_IsAllowed(int daysAhead)
    {
        SlotCalculator.ValidateDate(new DateOnly(2027, 7, 13).AddDays(daysAhead), DayBefore, Sarajevo);
    }

    [Theory]
    [InlineData(-1, "Datum ne može biti u prošlosti.")]
    [InlineData(31, "Termini se mogu pregledati najviše 30 dana unaprijed.")]
    public void Date_InPastOrBeyondThirtyDays_IsRejectedOnDateField(int daysAhead, string message)
    {
        var exception = Assert.Throws<ValidationException>(
            () => SlotCalculator.ValidateDate(new DateOnly(2027, 7, 13).AddDays(daysAhead), DayBefore, Sarajevo));

        Assert.Equal([message], exception.Errors["date"]);
    }

    [Fact]
    public void Today_IsLocalDate_NotUtcDate()
    {
        // 23:30 UTC 31.12. je već 1.1. u Sarajevu.
        var now = new DateTime(2026, 12, 31, 23, 30, 0, DateTimeKind.Utc);

        Assert.Throws<ValidationException>(() => SlotCalculator.ValidateDate(new DateOnly(2026, 12, 31), now, Sarajevo));
        SlotCalculator.ValidateDate(new DateOnly(2027, 1, 31), now, Sarajevo);
    }

    private static Court Court(int duration, params (string From, string To)[] intervals) => Court(duration, Date, intervals);

    private static Court Court(int duration, DateOnly date, params (string From, string To)[] intervals) => new()
    {
        SlotDurationMinutes = duration,
        Price = 40m,
        SportsFacility = new SportsFacility { City = new City() },
        Schedules = intervals
            .Select(interval => new CourtSchedule
            {
                DayOfWeek = date.DayOfWeek,
                StartTime = TimeOnly.Parse(interval.From),
                EndTime = TimeOnly.Parse(interval.To),
            })
            .ToList(),
    };

    private static CourtBlock Block(DateOnly date, string from, string to) =>
        new() { Date = date, StartTime = TimeOnly.Parse(from), EndTime = TimeOnly.Parse(to) };

    private static Reservation Reservation(DateOnly date, string from, string to, bool holdsSlot) =>
        new() { StartUtc = ToUtc(date, from), EndUtc = ToUtc(date, to), HoldsSlot = holdsSlot };

    private static DateTime ToUtc(DateOnly date, string time) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(TimeOnly.Parse(time)), Sarajevo);

    private static string LocalTime(DateTime utc) => TimeZoneInfo.ConvertTimeFromUtc(utc, Sarajevo).ToString("HH:mm");
}
