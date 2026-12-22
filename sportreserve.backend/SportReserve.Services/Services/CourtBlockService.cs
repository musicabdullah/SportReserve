using System.Globalization;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

// PR-9: blokada ne ide preko aktivne rezervacije. Datum i vrijeme blokade su lokalni, rezervacije su u UTC.
public class CourtBlockService(SportReserveDbContext context, IMapper mapper, IOptions<ReservationOptions> options)
    : BaseCRUDService<CourtBlockResponse, CourtBlockSearchObject, CourtBlock, CourtBlockRequest, CourtBlockRequest>(context, mapper)
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    protected override string NotFoundMessage => "Blokada ne postoji.";

    // Provjera rezervacija i upis su u istoj transakciji, uz zaključan red terena. Kreiranje rezervacije zaključava
    // isti red, pa rezervacija ne može nastati između provjere i upisa blokade.
    public override async Task<CourtBlockResponse> InsertAsync(CourtBlockRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = await Context.Database.BeginTransactionAsync(cancellationToken);
        await LockCourtAsync(request.CourtId, cancellationToken);
        var result = await base.InsertAsync(request, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    public override async Task<CourtBlockResponse> UpdateAsync(int id, CourtBlockRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = await Context.Database.BeginTransactionAsync(cancellationToken);
        await LockCourtAsync(request.CourtId, cancellationToken);
        var result = await base.UpdateAsync(id, request, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    protected override IQueryable<CourtBlock> AddFilter(IQueryable<CourtBlock> query, CourtBlockSearchObject search)
    {
        if (search.SportsFacilityId.HasValue)
        {
            var facilityId = search.SportsFacilityId.Value;
            query = query.Where(block => block.Court.SportsFacilityId == facilityId);
        }

        if (search.CourtId.HasValue)
        {
            var courtId = search.CourtId.Value;
            query = query.Where(block => block.CourtId == courtId);
        }

        if (search.DateFrom.HasValue)
        {
            var from = search.DateFrom.Value;
            query = query.Where(block => block.Date >= from);
        }

        if (search.DateTo.HasValue)
        {
            var to = search.DateTo.Value;
            query = query.Where(block => block.Date <= to);
        }

        return query;
    }

    protected override IQueryable<CourtBlock> ApplyOrdering(IQueryable<CourtBlock> query) =>
        query.OrderByDescending(block => block.Date).ThenByDescending(block => block.StartTime).ThenBy(block => block.Id);

    protected override Task BeforeInsertAsync(CourtBlock entity, CourtBlockRequest request, CancellationToken cancellationToken) =>
        ValidateAsync(entity.Id, request, changedFrom: null, cancellationToken);

    protected override Task BeforeUpdateAsync(CourtBlock entity, CourtBlockRequest request, CancellationToken cancellationToken)
    {
        ThrowIfStarted(entity, "Blokada koja je već počela se ne može mijenjati.");
        return ValidateAsync(entity.Id, request, changedFrom: entity, cancellationToken);
    }

    // Počela blokada ostaje kao zapis da je teren bio zatvoren.
    protected override Task BeforeDeleteAsync(CourtBlock entity, CancellationToken cancellationToken)
    {
        ThrowIfStarted(entity, "Blokada koja je već počela se ne može ukloniti.");
        return Task.CompletedTask;
    }

    protected override Task<CourtBlockResponse> MapResultAsync(CourtBlock entity, CancellationToken cancellationToken) =>
        GetByIdAsync(entity.Id, cancellationToken);

    private async Task ValidateAsync(int blockId, CourtBlockRequest request, CourtBlock? changedFrom, CancellationToken cancellationToken)
    {
        var date = request.Date!.Value;
        var start = request.StartTime!.Value;
        var end = request.EndTime!.Value;

        var errors = new Dictionary<string, string[]>();
        if (!await Context.Courts.AnyAsync(court => court.Id == request.CourtId, cancellationToken))
        {
            errors["courtId"] = ["Izabrani teren ne postoji."];
        }

        // Pri izmjeni se razlog provjerava samo kad se mijenja, da blokada s kasnije deaktiviranim razlogom ostane uredljiva.
        if (request.BlockReasonId != changedFrom?.BlockReasonId
            && !await ReferenceChecks.IsActiveAsync<BlockReason>(Context, request.BlockReasonId, cancellationToken))
        {
            errors["blockReasonId"] = ["Izabrani razlog blokade ne postoji ili nije aktivan."];
        }

        AddInvalidTimeError(errors, "startTime", date, start);
        AddInvalidTimeError(errors, "endTime", date, end);
        ReferenceChecks.ThrowIfAny(errors);

        var startUtc = ToUtc(date, start);
        var endUtc = ToUtc(date, end);
        if (startUtc <= DateTime.UtcNow)
        {
            ReferenceChecks.ThrowIfAny(new() { ["date"] = ["Blokada ne može početi u prošlosti."] });
        }

        var overlapping = await Context.CourtBlocks
            .AsNoTracking()
            .Where(block => block.CourtId == request.CourtId
                && block.Date == date
                && block.Id != blockId
                && block.StartTime < end
                && start < block.EndTime)
            .OrderBy(block => block.StartTime)
            .FirstOrDefaultAsync(cancellationToken);
        if (overlapping is not null)
        {
            ReferenceChecks.ThrowIfAny(new()
            {
                ["startTime"] =
                [
                    $"Teren već ima blokadu {FormatDate(overlapping.Date)} {overlapping.StartTime:HH\\:mm}–{overlapping.EndTime:HH\\:mm}.",
                ],
            });
        }

        // Aktivna rezervacija je ona koja zauzima termin (na čekanju ili potvrđena), isto kao u unique indeksu termina.
        var reservations = await Context.Reservations
            .AsNoTracking()
            .Where(reservation => reservation.CourtId == request.CourtId
                && reservation.HoldsSlot
                && reservation.StartUtc < endUtc
                && startUtc < reservation.EndUtc)
            .OrderBy(reservation => reservation.StartUtc)
            .Select(reservation => new AffectedReservationResponse(
                reservation.ReservationNumber,
                reservation.User.FirstName + " " + reservation.User.LastName,
                reservation.StartUtc,
                reservation.EndUtc))
            .ToListAsync(cancellationToken);
        if (reservations.Count > 0)
        {
            throw new ReservationConflictException(
                $"Blokada se preklapa s aktivnim rezervacijama ({reservations.Count}). Prvo ih otkažite, pa ponovo sačuvajte blokadu.",
                reservations);
        }
    }

    private void ThrowIfStarted(CourtBlock block, string message)
    {
        if (ToUtc(block.Date, block.StartTime) <= DateTime.UtcNow)
        {
            throw new BusinessException(message);
        }
    }

    // Pri prelasku na ljetno vrijeme sat 02:00–03:00 ne postoji, a ConvertTimeToUtc bi za njega bacio izuzetak.
    private void AddInvalidTimeError(Dictionary<string, string[]> errors, string field, DateOnly date, TimeOnly time)
    {
        if (_timeZone.IsInvalidTime(date.ToDateTime(time)))
        {
            errors[field] = [$"Vrijeme {time:HH\\:mm} ne postoji tog dana zbog prelaska na ljetno vrijeme."];
        }
    }

    private DateTime ToUtc(DateOnly date, TimeOnly time) => TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(time), _timeZone);

    private static string FormatDate(DateOnly date) => date.ToString("d.M.yyyy.", CultureInfo.InvariantCulture);

    // Prazna izmjena reda terena zaključava ga do kraja transakcije.
    private Task<int> LockCourtAsync(int courtId, CancellationToken cancellationToken) =>
        Context.Courts
            .Where(court => court.Id == courtId)
            .ExecuteUpdateAsync(setters => setters.SetProperty(court => court.IsActive, court => court.IsActive), cancellationToken);
}
