using SportReserve.Model.Enums;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Seed;

// Rezervacije, njihova historija, emailovi i pregledi objekata. Nastaju po pravilima koja važe i u radu,
// s tim da se granica predstojećih rezervacija po korisniku provjerava samo za trenutak pokretanja.
internal sealed class ReservationSeed
{
    private const int HistoryDays = 180;
    private const int UpcomingDays = 14;
    private const int MaxUpcomingPerUser = 3;
    private const int MinReservations = 250;
    private const int FacilityViewCount = 170;
    private const int NoShowCount = 3;
    private const int FailedEmailCount = 3;
    private const int MaxEmailAttempts = 5;
    private static readonly TimeSpan CancellationDeadline = TimeSpan.FromHours(2);

    private static readonly string[] Notes =
    [
        "Treba nam 10 markera.",
        "Dolazimo 10 minuta ranije.",
        "Molimo da se uključi rasvjeta.",
        "Prvi put dolazimo, treba nam pomoć oko svlačionice.",
    ];

    private readonly DateTime _nowUtc;
    private readonly TimeZoneInfo _timeZone;
    private readonly TimeSpan _hold;
    private readonly DateOnly _today;
    private readonly ReferenceSeed _reference;
    private readonly UserSeed _users;
    private readonly FacilitySeed _facilities;
    private readonly Random _random;
    private readonly List<Reservation> _reservations = [];
    private readonly HashSet<(User User, DateOnly Date)> _bookedDays = [];

    public ReservationSeed(
        DateTime nowUtc, TimeZoneInfo timeZone, int holdMinutes, DateOnly today,
        ReferenceSeed reference, UserSeed users, FacilitySeed facilities, Random random)
    {
        _nowUtc = nowUtc;
        _timeZone = timeZone;
        _hold = TimeSpan.FromMinutes(holdMinutes);
        _today = today;
        _reference = reference;
        _users = users;
        _facilities = facilities;
        _random = random;

        AddOverdue();
        AddMobileReservations();
        AddExpiredHolds();
        AddCancelledByDeactivation();
        AddRandomReservations();
        RebookCancelledSlot();
        MarkNoShows();

        if (_reservations.Count < MinReservations)
        {
            throw new InvalidOperationException(
                $"Seed je napravio samo {_reservations.Count} rezervacija, a potrebno je najmanje {MinReservations}.");
        }

        _reservations.Sort((first, second) => first.CreatedAt.CompareTo(second.CreatedAt));
        AssignNumbers();
        Emails = CreateEmails();
        FacilityViews = CreateFacilityViews();
    }

    private enum Outcome
    {
        Kept,
        CancelledByUser,
        CancelledByAdmin,
        HoldExpired,
        AccountDeactivated,
    }

    public IReadOnlyList<EmailNotification> Emails { get; }
    public IReadOnlyList<FacilityView> FacilityViews { get; }

    public IEnumerable<BaseEntity> All =>
        [.. _reservations, .. _reservations.SelectMany(reservation => reservation.StatusHistory), .. Emails, .. FacilityViews];

    // Dvije potvrđene kojima je termin upravo prošao: Worker ih treba prebaciti u "Završena".
    private void AddOverdue()
    {
        var latestSlots = _facilities.Courts
            .Where(court => court.IsActive && court.SportsFacility.IsActive)
            .Select(court => FreeSlots(court, _today.AddDays(-1)).Concat(FreeSlots(court, _today))
                .Where(slot => slot.EndUtc <= _nowUtc)
                .MaxBy(slot => slot.EndUtc))
            .OfType<Slot>()
            .OrderByDescending(slot => slot.EndUtc)
            .Take(2)
            .ToList();

        for (var i = 0; i < latestSlots.Count; i++)
        {
            Book(_users.Others[i], latestSlots[i], Outcome.Kept, isCompletedOnTime: false);
        }
    }

    private void AddMobileReservations()
    {
        const int pastCount = 35;
        Court[] favourites =
        [
            _facilities.FindCourt("SC Neretva", "Teren A"),
            _facilities.FindCourt("Tenis klub Hum", "Teren 2"),
            _facilities.FindCourt("SC Neretva", "Teren A"),
            _facilities.FindCourt("Padel Point", "Teren 1"),
            _facilities.FindCourt("SC Neretva", "Teren B"),
            _facilities.FindCourt("Arena Centar", "Dvorana 2"),
            _facilities.FindCourt("Dvorana Mejdan", "Sala za fudbal"),
        ];

        for (var i = 0; i < pastCount; i++)
        {
            var outcome = i == 20 ? Outcome.CancelledByAdmin : i % 9 == 4 ? Outcome.CancelledByUser : Outcome.Kept;
            BookRandomSlot(_users.Mobile, favourites[i % favourites.Length], _today.AddDays(-2 - (i * 5)), outcome);
        }

        BookRandomSlot(_users.Mobile, favourites[0], _today.AddDays(3), Outcome.Kept);
        BookRandomSlot(_users.Mobile, favourites[1], _today.AddDays(7), Outcome.Kept);
    }

    private void AddExpiredHolds()
    {
        int[] daysAgo = [3, 17, 48, 90];
        for (var i = 0; i < daysAgo.Length; i++)
        {
            BookRandomSlot(
                _users.Others[i], _facilities.FindCourt("Padel Point", "Teren 2"), _today.AddDays(-daysAgo[i]), Outcome.HoldExpired);
        }
    }

    private void AddCancelledByDeactivation()
    {
        foreach (var user in _users.Others.Where(user => !user.IsActive))
        {
            BookRandomSlot(
                user, _facilities.FindCourt("Dvorana Mejdan", "Velika sala"), _today.AddDays(4), Outcome.AccountDeactivated);
        }
    }

    private void AddRandomReservations()
    {
        for (var day = -HistoryDays; day <= UpcomingDays; day++)
        {
            var count = day < -30 ? _random.Next(1, 3) : 2;
            for (var i = 0; i < count; i++)
            {
                AddRandomReservation(_today.AddDays(day));
            }
        }
    }

    // Slučajan izbor može pogoditi zatvoren dan ili korisnika bez slobodnog mjesta, pa se proba nekoliko puta.
    private void AddRandomReservation(DateOnly date)
    {
        const int maxAttempts = 30;
        for (var attempt = 0; attempt < maxAttempts; attempt++)
        {
            var user = Pick(_users.Others);
            var localCourts = _facilities.Courts.Where(court => court.SportsFacility.City == user.City).ToList();
            var court = localCourts.Count > 0 && _random.NextDouble() < 0.7 ? Pick(localCourts) : Pick(_facilities.Courts);

            var roll = _random.NextDouble();
            var outcome = roll < 0.07 ? Outcome.CancelledByUser : roll < 0.11 ? Outcome.CancelledByAdmin : Outcome.Kept;
            if (BookRandomSlot(user, court, date, outcome))
            {
                return;
            }
        }
    }

    // Termin otkazane rezervacije je ponovo slobodan, pa ga uzima drugi korisnik.
    private void RebookCancelledSlot()
    {
        var cancelledReservations = _reservations
            .Where(reservation => reservation.ReservationStatus == _reference.Cancelled
                && reservation.ConfirmedAt is not null
                && reservation.StatusHistory.Last().Actor == StatusChangeActor.User
                && reservation.EndUtc < _nowUtc)
            .ToList();

        foreach (var cancelled in cancelledReservations)
        {
            var slot = new Slot(cancelled.Court, LocalDate(cancelled.StartUtc), cancelled.StartUtc, cancelled.EndUtc);
            var releasedAt = cancelled.StatusHistory.Last().CreatedAt;
            if (_users.Others.Any(user => Book(user, slot, Outcome.Kept, createdAfter: releasedAt)))
            {
                return;
            }
        }
    }

    private void MarkNoShows()
    {
        var completed = _reservations
            .Where(reservation => reservation.ReservationStatus == _reference.Completed
                && reservation.User != _users.Mobile
                && reservation.EndUtc < _nowUtc.AddDays(-2))
            .ToList();

        for (var i = 1; i <= NoShowCount; i++)
        {
            var reservation = completed[completed.Count * i / (NoShowCount + 1)];
            ChangeStatus(reservation, _reference.NoShow, reservation.EndUtc.AddHours(1), StatusChangeActor.Admin, _users.Admin);
        }
    }

    private bool BookRandomSlot(User user, Court court, DateOnly date, Outcome outcome)
    {
        var slots = FreeSlots(court, date).ToList();
        return slots.Count > 0 && Book(user, Pick(slots), outcome);
    }

    private bool Book(User user, Slot slot, Outcome outcome, bool isCompletedOnTime = true, DateTime? createdAfter = null)
    {
        // Rezerviše se najviše sedmicu prije zadnjeg mogućeg trenutka, pa je termin uvijek manje od 30 dana unaprijed.
        var latest = Earlier(slot.StartUtc.AddHours(-3), _nowUtc.AddHours(-2));
        if (user.ModifiedAt is { } deactivatedAt)
        {
            latest = Earlier(latest, deactivatedAt.AddHours(-2));
        }

        var earliest = Later(Later(user.CreatedAt, createdAfter ?? DateTime.MinValue), latest.AddDays(-7));
        if (earliest >= latest || !CanBook(user, slot, outcome))
        {
            return false;
        }

        var reservation = CreatePending(user, slot, Between(earliest, latest));
        _reservations.Add(reservation);
        _bookedDays.Add((user, slot.Date));

        if (outcome == Outcome.HoldExpired)
        {
            ChangeStatus(
                reservation, _reference.Cancelled, reservation.HoldExpiresUtc.AddSeconds(30), StatusChangeActor.System,
                note: "Rezervacija nije potvrđena na vrijeme");
            return true;
        }

        var confirmedAt = reservation.CreatedAt + (_hold / 2);
        reservation.ConfirmedAt = confirmedAt;
        ChangeStatus(reservation, _reference.Confirmed, confirmedAt, StatusChangeActor.User, user);

        if (outcome == Outcome.CancelledByUser)
        {
            // Korisniku je razlog opcionalan, pa ga dio otkazanih nema.
            var reason = _random.Next(3) == 0 ? null : Pick(_reference.UserCancellationReasons);
            ChangeStatus(
                reservation, _reference.Cancelled, CancellationTime(confirmedAt, slot), StatusChangeActor.User, user, reason);
        }
        else if (outcome == Outcome.CancelledByAdmin)
        {
            var isWeather = slot.Court.CourtType == _reference.Outdoor && _random.Next(2) == 0;
            ChangeStatus(
                reservation, _reference.Cancelled, CancellationTime(confirmedAt, slot), StatusChangeActor.Admin, _users.Admin,
                isWeather ? _reference.BadWeather : _reference.CourtFailure);
        }
        else if (outcome == Outcome.AccountDeactivated)
        {
            ChangeStatus(
                reservation, _reference.Cancelled, user.ModifiedAt!.Value, StatusChangeActor.Admin, _users.Admin,
                note: "Deaktivacija korisničkog računa");
        }
        else if (isCompletedOnTime && slot.EndUtc <= _nowUtc)
        {
            var completedAt = Earlier(slot.EndUtc.AddMinutes(_random.Next(15)), _nowUtc);
            ChangeStatus(reservation, _reference.Completed, completedAt, StatusChangeActor.System);
        }

        return true;
    }

    private bool CanBook(User user, Slot slot, Outcome outcome)
    {
        // Neaktivan teren, objekat ili korisnik ima samo rezervacije iz vremena prije deaktivacije.
        // Poređenje s praznim ModifiedAt je netačno, pa aktivni prolaze.
        if (slot.Court.ModifiedAt < slot.EndUtc
            || slot.Court.SportsFacility.ModifiedAt < slot.EndUtc
            || (user.ModifiedAt < slot.EndUtc && outcome != Outcome.AccountDeactivated))
        {
            return false;
        }

        var upcomingCount = _reservations.Count(reservation =>
            reservation.User == user && reservation.HoldsSlot && reservation.StartUtc > _nowUtc);

        return upcomingCount < MaxUpcomingPerUser && !_bookedDays.Contains((user, slot.Date));
    }

    private Reservation CreatePending(User user, Slot slot, DateTime createdAt)
    {
        var reservation = new Reservation
        {
            User = user,
            Court = slot.Court,
            StartUtc = slot.StartUtc,
            EndUtc = slot.EndUtc,
            Price = slot.Court.Price,
            Note = _random.Next(6) == 0 ? Pick(Notes) : null,
            CreatedAt = createdAt,
            HoldExpiresUtc = createdAt + _hold,
        };
        ChangeStatus(reservation, _reference.Pending, createdAt, StatusChangeActor.User, user);
        return reservation;
    }

    private void ChangeStatus(
        Reservation reservation, ReservationStatus newStatus, DateTime changedAt, StatusChangeActor actor, User? changedBy = null,
        CancellationReason? reason = null, string? note = null)
    {
        reservation.StatusHistory.Add(new ReservationStatusHistory
        {
            Reservation = reservation,
            OldStatus = reservation.ReservationStatus,
            NewStatus = newStatus,
            Actor = actor,
            ChangedByUser = changedBy,
            CancellationReason = reason,
            Note = note,
            CreatedAt = changedAt,
        });
        reservation.ReservationStatus = newStatus;
        reservation.HoldsSlot = newStatus == _reference.Pending || newStatus == _reference.Confirmed;
        reservation.ModifiedAt = changedAt;
    }

    private IEnumerable<Slot> FreeSlots(Court court, DateOnly date)
    {
        var duration = TimeSpan.FromMinutes(court.SlotDurationMinutes);
        foreach (var schedule in court.Schedules.Where(schedule => schedule.DayOfWeek == date.DayOfWeek))
        {
            // Termin koji ne stane do kraja intervala se ne nudi.
            for (var start = schedule.StartTime; schedule.EndTime - start >= duration; start = start.Add(duration))
            {
                var end = start.Add(duration);
                var slot = new Slot(court, date, ToUtc(date, start), ToUtc(date, end));
                var isBlocked = _facilities.Blocks.Any(block =>
                    block.Court == court && block.Date == date && block.StartTime < end && start < block.EndTime);

                // I otkazani termin se ovdje računa kao zauzet. Ponovo ga rezerviše samo RebookCancelledSlot, poslije otkazivanja.
                var isTaken = _reservations.Any(reservation =>
                    reservation.Court == court && reservation.StartUtc < slot.EndUtc && slot.StartUtc < reservation.EndUtc);

                if (!isBlocked && !isTaken)
                {
                    yield return slot;
                }
            }
        }
    }

    private void AssignNumbers()
    {
        foreach (var year in _reservations.GroupBy(reservation => LocalDate(reservation.CreatedAt).Year))
        {
            var number = 0;
            foreach (var reservation in year)
            {
                number++;
                reservation.ReservationNumber = $"R-{year.Key}-{number:00000}";
            }
        }
    }

    private List<EmailNotification> CreateEmails()
    {
        var reservationEmails = _reservations
            .SelectMany(reservation => reservation.StatusHistory)
            .Where(history => history.NewStatus == _reference.Confirmed
                || (history.NewStatus == _reference.Cancelled && history.OldStatus == _reference.Confirmed))
            .Select(history => Email(
                history.Reservation.User,
                history.NewStatus == _reference.Confirmed ? EmailType.ReservationConfirmed : EmailType.ReservationCancelled,
                history.CreatedAt,
                history.Reservation))
            .ToList();

        for (var i = 1; i <= FailedEmailCount; i++)
        {
            var failed = reservationEmails[reservationEmails.Count * i / (FailedEmailCount + 1)];
            failed.Status = EmailStatus.Failed;
            failed.Attempts = MaxEmailAttempts;
            failed.SentAt = null;
            failed.Error = "SMTP server nije odgovorio na vrijeme.";
        }

        return
        [
            .. reservationEmails,
            .. _users.PasswordResetCodes.Select(code => Email(code.User, EmailType.PasswordReset, code.CreatedAt)),
            .. _users.Others.Where(user => !user.IsActive)
                .Select(user => Email(user, EmailType.AccountDeactivated, user.ModifiedAt!.Value)),
        ];
    }

    private static EmailNotification Email(User user, EmailType type, DateTime requestedAt, Reservation? reservation = null) =>
        new()
        {
            MessageId = Guid.NewGuid(),
            Type = type,
            Status = EmailStatus.Sent,
            RecipientEmail = user.Email,
            Attempts = 1,
            User = user,
            Reservation = reservation,
            CreatedAt = requestedAt.AddSeconds(1),
            SentAt = requestedAt.AddSeconds(3),
        };

    private List<FacilityView> CreateFacilityViews()
    {
        var facilities = _facilities.Facilities.Where(facility => facility.IsActive).ToList();
        var users = _users.Others.Where(user => user.IsActive).ToList();
        var views = new List<FacilityView>();

        for (var i = 0; i < FacilityViewCount; i++)
        {
            // Svaki peti pregled je od korisnika "mobile". Većina je iz zadnjih 30 dana, jer te preglede koriste preporuke.
            var user = i % 5 == 0 ? _users.Mobile : Pick(users);
            var days = i % 4 == 0 ? 150 : 30;
            var localFacilities = facilities.Where(facility => facility.City == user.City).ToList();

            views.Add(new FacilityView
            {
                User = user,
                SportsFacility = localFacilities.Count > 0 && _random.NextDouble() < 0.6 ? Pick(localFacilities) : Pick(facilities),
                CreatedAt = Between(Later(user.CreatedAt, _nowUtc.AddDays(-days)), _nowUtc),
            });
        }

        return views;
    }

    // Poslije potvrde, a najkasnije 2 h prije početka.
    private DateTime CancellationTime(DateTime confirmedAt, Slot slot) =>
        Between(confirmedAt, Earlier(slot.StartUtc - CancellationDeadline, _nowUtc.AddMinutes(-1)));

    private DateTime ToUtc(DateOnly date, TimeOnly time) => TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(time), _timeZone);

    private DateOnly LocalDate(DateTime utc) => DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(utc, _timeZone));

    private DateTime Between(DateTime from, DateTime to) => from.AddSeconds(_random.Next((int)(to - from).TotalSeconds));

    private T Pick<T>(IReadOnlyList<T> items) => items[_random.Next(items.Count)];

    private static DateTime Earlier(DateTime first, DateTime second) => first < second ? first : second;

    private static DateTime Later(DateTime first, DateTime second) => first > second ? first : second;

    private sealed record Slot(Court Court, DateOnly Date, DateTime StartUtc, DateTime EndUtc);
}
