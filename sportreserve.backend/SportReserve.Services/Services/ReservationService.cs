using System.Globalization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Messages;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Availability;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Messaging;
using SportReserve.Services.Security;
using SportReserve.Services.StateMachines;

namespace SportReserve.Services.Services;

public class ReservationService(
    SportReserveDbContext context,
    IAvailabilityService availability,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IOptions<ReservationOptions> options,
    ILogger<ReservationService> logger) : IReservationService
{
    public const string SlotTakenMessage = "Termin više nije dostupan. Osvježite termine.";
    public const string ChangedMessage = "Rezervacija je upravo promijenjena. Osvježite podatke.";
    public const string NotFoundMessage = "Rezervacija ne postoji.";
    public const string RetryMessage = "Rezervacija nije sačuvana. Pokušajte ponovo.";

    private const int MaxHoldAttempts = 3;

    // Unique greška se prepoznaje po koloni u poruci baze (isto na SQL Serveru i SQLite-u).
    private const string NumberColumn = nameof(Reservation.ReservationNumber);
    private const string SlotColumn = nameof(Reservation.StartUtc);

    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    // Broj rezervacije je najveći broj godine + 1, pa ga dva istovremena zahtjeva na različitim terenima mogu uzeti
    // oba. Tada unique indeks odbije drugi upis i cijela operacija se ponavlja s novim brojem.
    public async Task<ReservationDetailsResponse> HoldAsync(ReservationHoldRequest request, CancellationToken cancellationToken)
    {
        var startUtc = request.StartUtc!.Value.Kind == DateTimeKind.Local
            ? request.StartUtc.Value.ToUniversalTime()
            : DateTime.SpecifyKind(request.StartUtc.Value, DateTimeKind.Utc);

        for (var attempt = 1; ; attempt++)
        {
            context.ChangeTracker.Clear();
            try
            {
                return await TryHoldAsync(request.CourtId, startUtc, cancellationToken);
            }
            catch (DbUpdateConcurrencyException)
            {
                throw new ConflictException(ChangedMessage);
            }
            catch (DbUpdateException exception) when (IsUniqueViolation(exception, NumberColumn) && attempt < MaxHoldAttempts)
            {
                logger.LogWarning("Broj rezervacije je zauzet istovremenim zahtjevom, pokušaj {Attempt}.", attempt);
            }
            catch (DbUpdateException exception) when (IsUniqueViolation(exception, SlotColumn))
            {
                // Zadnja linija odbrane (PR-2): provjera termina je prošla, a indeks termina je ipak odbio upis.
                throw new ConflictException(SlotTakenMessage);
            }
            catch (DbUpdateException exception) when (IsUniqueViolation(exception, NumberColumn))
            {
                throw new ConflictException(RetryMessage);
            }
        }
    }

    public async Task<ReservationDetailsResponse> ConfirmAsync(
        int id, ReservationConfirmRequest request, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        await using var transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        var reservation = await FindOwnAsync(id, cancellationToken);

        // Isti red kao kreiranje: teren pa korisnik, prije provjere i izmjene rezervacije.
        await RowLocks.LockCourtAsync(context, reservation.CourtId, cancellationToken);
        await RowLocks.LockUserAsync(context, userId, cancellationToken);
        var courtAvailable = await context.Courts.AnyAsync(
            court => court.Id == reservation.CourtId && court.IsActive && court.SportsFacility.IsActive, cancellationToken);
        if (!courtAvailable)
        {
            throw new ConflictException(SlotTakenMessage);
        }

        var statuses = await SystemStatuses.LoadAsync(context, cancellationToken);
        reservation.Note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim();
        ReservationStateMachine.ChangeStatus(
            reservation,
            reservation.ReservationStatus,
            statuses[ReservationStatusCodes.Confirmed],
            new StatusChange(StatusChangeActor.User, userId),
            DateTime.UtcNow);
        await context.SaveReservationsAsync(cancellationToken);
        await transaction.CommitAsync(CancellationToken.None);

        logger.LogInformation("Korisnik {UserId} je potvrdio rezervaciju {ReservationId}.", userId, reservation.Id);
        await PublishAsync(EmailType.ReservationConfirmed, userId, reservation.Id);
        return await GetByIdAsync(reservation.Id, cancellationToken);
    }

    // Historija upućuje na korisnika, pa bi izmjena rezervacije prije zaključavanja korisnika mogla dati deadlock s
    // deaktivacijom računa, koja prvo zaključa korisnika pa mijenja njegove rezervacije.
    public async Task<ReservationDetailsResponse> CancelAsync(
        int id, ReservationCancelRequest request, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        await using var transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        await RowLocks.LockUserAsync(context, userId, cancellationToken);
        var reservation = await FindOwnAsync(id, cancellationToken);

        if (request.CancellationReasonId is { } reasonId
            && !await ReferenceChecks.IsActiveAsync<CancellationReason>(context, reasonId, cancellationToken))
        {
            ReferenceChecks.ThrowIfAny(new()
            {
                ["cancellationReasonId"] = ["Izabrani razlog otkazivanja ne postoji ili nije aktivan."],
            });
        }

        var wasConfirmed = reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed;
        var statuses = await SystemStatuses.LoadAsync(context, cancellationToken);
        ReservationStateMachine.ChangeStatus(
            reservation,
            reservation.ReservationStatus,
            statuses[ReservationStatusCodes.Cancelled],
            new StatusChange(StatusChangeActor.User, userId, request.CancellationReasonId),
            DateTime.UtcNow);
        await context.SaveReservationsAsync(cancellationToken);
        await transaction.CommitAsync(CancellationToken.None);

        logger.LogInformation("Korisnik {UserId} je otkazao rezervaciju {ReservationId}.", userId, reservation.Id);

        // Odustajanje od rezervacije na čekanju ne šalje email, jer korisnik rezervaciju nije ni potvrdio.
        if (wasConfirmed)
        {
            await PublishAsync(EmailType.ReservationCancelled, userId, reservation.Id);
        }

        return await GetByIdAsync(reservation.Id, cancellationToken);
    }

    // Lista ima samo potvrđene rezervacije; rezervacija koja je ostala na čekanju se ne prikazuje.
    public Task<PagedResult<ReservationResponse>> GetPagedAsync(MyReservationSearchObject search, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var nowUtc = DateTime.UtcNow;
        var query = context.Reservations
            .AsNoTracking()
            .Where(reservation => reservation.UserId == userId && reservation.ConfirmedAt != null);

        query = search.Tab switch
        {
            MyReservationTab.Upcoming => query.Where(reservation =>
                reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed && reservation.StartUtc > nowUtc),
            MyReservationTab.Completed => query.Where(reservation =>
                reservation.ReservationStatus.Code == ReservationStatusCodes.Completed || !reservation.ReservationStatus.IsSystem),
            MyReservationTab.Cancelled => query.Where(reservation =>
                reservation.ReservationStatus.Code == ReservationStatusCodes.Cancelled),
            _ => query,
        };

        if (search is { Year: { } year, Month: { } month })
        {
            var firstDay = new DateOnly(year, month, 1);
            var fromUtc = LocalDates.StartOfDayUtc(firstDay, _timeZone);
            var toUtc = LocalDates.StartOfDayUtc(firstDay.AddMonths(1), _timeZone);
            query = query.Where(reservation => reservation.StartUtc >= fromUtc && reservation.StartUtc < toUtc);
        }

        if (search.SportId.HasValue)
        {
            var sportId = search.SportId.Value;
            query = query.Where(reservation => reservation.Court.SportId == sportId);
        }

        // Prvo predstojeće od najbliže, pa ostale od najnovijeg termina. Mobilna ih na kartici "Sve" dijeli u dvije
        // sekcije, a zbog stranica ih ne može sama presložiti.
        query = query
            .OrderBy(reservation =>
                reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed && reservation.StartUtc > nowUtc ? 0 : 1)
            .ThenBy(reservation =>
                reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed && reservation.StartUtc > nowUtc
                    ? (DateTime?)reservation.StartUtc
                    : null)
            .ThenByDescending(reservation => reservation.StartUtc)
            .ThenByDescending(reservation => reservation.Id);

        return query.Select(ReservationProjections.List).ToPagedResultAsync(search, cancellationToken);
    }

    // Detalj je dostupan i za rezervaciju na čekanju, jer ga ekran sažetka prikazuje prije potvrde.
    public async Task<ReservationDetailsResponse> GetByIdAsync(int id, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var details = await context.Reservations
            .AsNoTracking()
            .Where(reservation => reservation.Id == id && reservation.UserId == userId)
            .Select(ReservationProjections.Details)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

        // Korisnik vidi da je rezervaciju promijenio administrator, ali ne i njegovo ime.
        return details with
        {
            History = details.History
                .Select(entry => entry.Actor == StatusChangeActor.Admin ? entry with { ChangedByName = null } : entry)
                .ToList(),
        };
    }

    // Termin se ne može potvrditi kad počne, pa ni rok potvrde ne ide preko početka.
    public static DateTime GetHoldDeadline(DateTime nowUtc, DateTime startUtc, int holdMinutes)
    {
        var deadline = nowUtc.AddMinutes(holdMinutes);
        return deadline < startUtc ? deadline : startUtc;
    }

    // Termin se provjerava tek kad su redovi terena i korisnika zaključani: tako ni blokada ni drugi zahtjev istog
    // korisnika (PR-3, jedna rezervacija na čekanju) ne mogu proći između provjere i upisa.
    private async Task<ReservationDetailsResponse> TryHoldAsync(int courtId, DateTime startUtc, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var nowUtc = DateTime.UtcNow;

        await using var transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        await RowLocks.LockCourtAsync(context, courtId, cancellationToken);
        await RowLocks.LockUserAsync(context, userId, cancellationToken);

        // Token je mogao biti provjeren prije nego što je administrator deaktivirao račun.
        if (!await context.Users.AnyAsync(user => user.Id == userId && user.IsActive, cancellationToken))
        {
            throw new ForbiddenException(AuthService.AccountDeactivatedMessage);
        }

        var statuses = await SystemStatuses.LoadAsync(context, cancellationToken);
        await CancelPendingAsync(userId, statuses, nowUtc, cancellationToken);

        var date = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(startUtc, _timeZone));
        var slot = (await availability.GetSlotsAsync(courtId, date, cancellationToken))
            .FirstOrDefault(slot => slot.StartUtc == startUtc);
        if (slot is not { Status: SlotStatus.Free })
        {
            throw new ConflictException(SlotTakenMessage);
        }

        var upcoming = await context.Reservations.CountAsync(
            reservation => reservation.UserId == userId && reservation.HoldsSlot && reservation.StartUtc > nowUtc,
            cancellationToken);
        if (upcoming >= ReservationRules.MaxUpcomingReservations)
        {
            throw new BusinessException(
                $"Možete imati najviše {ReservationRules.MaxUpcomingReservations} predstojeće rezervacije. Otkažite neku da biste rezervisali novi termin.");
        }

        var reservation = new Reservation
        {
            ReservationNumber = await NextNumberAsync(nowUtc, cancellationToken),
            UserId = userId,
            CourtId = courtId,
            StartUtc = slot.StartUtc,
            EndUtc = slot.EndUtc,
            Price = slot.Price,
            HoldExpiresUtc = GetHoldDeadline(nowUtc, slot.StartUtc, options.Value.HoldMinutes),
        };
        ReservationStateMachine.Hold(reservation, statuses[ReservationStatusCodes.Pending], userId, nowUtc);
        context.Reservations.Add(reservation);
        await context.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(CancellationToken.None);

        logger.LogInformation("Korisnik {UserId} je zadržao termin, rezervacija {ReservationId}.", userId, reservation.Id);
        return await GetByIdAsync(reservation.Id, cancellationToken);
    }

    // Korisnik ima najviše jednu rezervaciju na čekanju: novi izbor termina otkazuje prethodni. Otkazuje se prije
    // provjere termina, da korisnik koji ponovo izabere isti termin ne vidi svoju rezervaciju kao zauzet termin.
    private async Task CancelPendingAsync(
        int userId, IReadOnlyDictionary<string, ReservationStatus> statuses, DateTime nowUtc, CancellationToken cancellationToken)
    {
        var pending = await context.Reservations
            .Where(reservation => reservation.UserId == userId && reservation.ReservationStatus.Code == ReservationStatusCodes.Pending)
            .ToListAsync(cancellationToken);
        if (pending.Count == 0)
        {
            return;
        }

        foreach (var reservation in pending)
        {
            ReservationStateMachine.ChangeStatus(
                reservation,
                statuses[ReservationStatusCodes.Pending],
                statuses[ReservationStatusCodes.Cancelled],
                new StatusChange(StatusChangeActor.System, null, Note: ReservationNotes.ReplacedByAnotherSlot),
                nowUtc);
        }

        await context.SaveChangesAsync(cancellationToken);
    }

    // Seed i nove rezervacije broje po godini lokalnog vremena kreiranja. Pet cifara ima isti broj znakova, pa je
    // najveći broj ujedno i najveći tekst.
    private async Task<string> NextNumberAsync(DateTime nowUtc, CancellationToken cancellationToken)
    {
        var prefix = $"R-{TimeZoneInfo.ConvertTimeFromUtc(nowUtc, _timeZone).Year}-";
        var last = await context.Reservations
            .Where(reservation => reservation.ReservationNumber.StartsWith(prefix))
            .MaxAsync(reservation => (string?)reservation.ReservationNumber, cancellationToken);
        var next = last is null ? 1 : int.Parse(last[prefix.Length..], CultureInfo.InvariantCulture) + 1;
        return $"{prefix}{next:00000}";
    }

    // Tuđa rezervacija se ponaša kao nepostojeća, da se ne otkrije da postoji.
    private async Task<Reservation> FindOwnAsync(int id, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        return await context.Reservations
            .Include(reservation => reservation.ReservationStatus)
            .FirstOrDefaultAsync(reservation => reservation.Id == id && reservation.UserId == userId, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
    }

    private Task PublishAsync(EmailType type, int userId, int reservationId) =>
        publisher.PublishAsync(new EmailRequested
        {
            MessageId = Guid.NewGuid(),
            Type = type,
            UserId = userId,
            ReservationId = reservationId,
        });

    // SQL Server: "Cannot insert duplicate key row ... with unique index 'IX_Reservations_CourtId_StartUtc'",
    // SQLite: "UNIQUE constraint failed: Reservations.CourtId, Reservations.StartUtc".
    private static bool IsUniqueViolation(DbUpdateException exception, string column) =>
        exception is not DbUpdateConcurrencyException
        && exception.InnerException?.Message is { } message
        && message.Contains("unique", StringComparison.OrdinalIgnoreCase)
        && message.Contains(column, StringComparison.Ordinal);
}
