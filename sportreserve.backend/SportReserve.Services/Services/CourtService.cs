using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

public class CourtService(SportReserveDbContext context, IMapper mapper)
    : BaseCRUDService<CourtResponse, CourtSearchObject, Court, CourtInsertRequest, CourtUpdateRequest>(context, mapper)
{
    protected override string NotFoundMessage => "Teren ne postoji.";

    protected override Expression<Func<Court, bool>> InUse => court =>
        Context.Reservations.Any(reservation => reservation.CourtId == court.Id)
        || Context.CourtBlocks.Any(block => block.CourtId == court.Id);

    // Potvrda rezervacije i izmjena rasporeda zaključavaju isti red terena, pa ne mogu proći između provjere i upisa.
    public override async Task<CourtResponse> UpdateAsync(int id, CourtUpdateRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = await Context.Database.BeginTransactionAsync(cancellationToken);
        await RowLocks.LockCourtAsync(Context, id, cancellationToken);
        var result = await base.UpdateAsync(id, request, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    protected override IQueryable<Court> AddFilter(IQueryable<Court> query, CourtSearchObject search)
    {
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(court => court.Name.Contains(fts));
        }

        if (search.SportsFacilityId.HasValue)
        {
            var facilityId = search.SportsFacilityId.Value;
            query = query.Where(court => court.SportsFacilityId == facilityId);
        }

        if (search.SportId.HasValue)
        {
            var sportId = search.SportId.Value;
            query = query.Where(court => court.SportId == sportId);
        }

        if (search.IsActive.HasValue)
        {
            var isActive = search.IsActive.Value;
            query = query.Where(court => court.IsActive == isActive);
        }

        return query;
    }

    protected override IQueryable<Court> ApplyOrdering(IQueryable<Court> query) =>
        query.OrderBy(court => court.SportsFacility.Name).ThenBy(court => court.Name).ThenBy(court => court.Id);

    // Teren se smije dodati i neaktivnom objektu, da se objekat pripremi prije otvaranja.
    protected override async Task BeforeInsertAsync(Court entity, CourtInsertRequest request, CancellationToken cancellationToken)
    {
        var errors = new Dictionary<string, string[]>();
        if (!await Context.SportsFacilities.AnyAsync(facility => facility.Id == request.SportsFacilityId, cancellationToken))
        {
            errors["sportsFacilityId"] = ["Izabrani objekat ne postoji."];
        }

        await AddReferenceErrorsAsync(errors, request, changedFrom: null, cancellationToken);
        ReferenceChecks.ThrowIfAny(errors);
    }

    protected override async Task BeforeUpdateAsync(Court entity, CourtUpdateRequest request, CancellationToken cancellationToken)
    {
        var errors = new Dictionary<string, string[]>();
        await AddReferenceErrorsAsync(errors, request, changedFrom: entity, cancellationToken);
        if (request.SlotDurationMinutes > entity.SlotDurationMinutes)
        {
            await AddShortIntervalErrorAsync(errors, entity.Id, request.SlotDurationMinutes, cancellationToken);
        }

        ReferenceChecks.ThrowIfAny(errors);

        if (entity.IsActive && !request.IsActive)
        {
            var now = DateTime.UtcNow;
            var upcoming = await Context.Reservations.CountAsync(
                reservation => reservation.CourtId == entity.Id
                    && reservation.ReservationStatus.Code == ReservationStatusCodes.Confirmed
                    && reservation.StartUtc > now,
                cancellationToken);
            if (upcoming > 0)
            {
                throw new BusinessException(
                    $"Teren {entity.Name} se ne može deaktivirati jer ima predstojeće potvrđene rezervacije ({upcoming}). Prvo ih otkažite.");
            }
        }
    }

    // Raspored je dio terena i briše se s njim u istom SaveChanges. Rezervacije i blokade se nikad ne brišu.
    protected override async Task BeforeDeleteAsync(Court entity, CancellationToken cancellationToken)
    {
        ThrowIfInUse(
            $"Teren {entity.Name}",
            ("rezervacije", await Context.Reservations.CountAsync(reservation => reservation.CourtId == entity.Id, cancellationToken)),
            ("blokade", await Context.CourtBlocks.CountAsync(block => block.CourtId == entity.Id, cancellationToken)));

        Context.CourtSchedules.RemoveRange(
            await Context.CourtSchedules.Where(schedule => schedule.CourtId == entity.Id).ToListAsync(cancellationToken));
    }

    protected override Task<CourtResponse> MapResultAsync(Court entity, CancellationToken cancellationToken) =>
        GetByIdAsync(entity.Id, cancellationToken);

    // PR-9: interval rasporeda mora imati mjesta bar za jedan termin i poslije produženja termina.
    private async Task AddShortIntervalErrorAsync(
        Dictionary<string, string[]> errors, int courtId, int slotDuration, CancellationToken cancellationToken)
    {
        var schedules = await Context.CourtSchedules
            .AsNoTracking()
            .Where(schedule => schedule.CourtId == courtId)
            .OrderBy(schedule => schedule.DayOfWeek)
            .ThenBy(schedule => schedule.StartTime)
            .ToListAsync(cancellationToken);
        var tooShort = schedules.FirstOrDefault(schedule => (schedule.EndTime - schedule.StartTime).TotalMinutes < slotDuration);
        if (tooShort is not null)
        {
            errors["slotDurationMinutes"] =
            [
                $"Raspored ima interval kraći od {slotDuration} minuta ({CourtScheduleService.Describe(tooShort)}). Prvo izmijenite raspored.",
            ];
        }
    }

    // Pri izmjeni se provjerava samo šifarnik koji se mijenja, da teren s kasnije deaktiviranom podlogom ostane uredljiv.
    private async Task AddReferenceErrorsAsync(
        Dictionary<string, string[]> errors, CourtUpdateRequest request, Court? changedFrom, CancellationToken cancellationToken)
    {
        if (request.SportId != changedFrom?.SportId
            && !await ReferenceChecks.IsActiveAsync<Sport>(Context, request.SportId, cancellationToken))
        {
            errors["sportId"] = ["Izabrani sport ne postoji ili nije aktivan."];
        }

        if (request.SurfaceTypeId != changedFrom?.SurfaceTypeId
            && !await ReferenceChecks.IsActiveAsync<SurfaceType>(Context, request.SurfaceTypeId, cancellationToken))
        {
            errors["surfaceTypeId"] = ["Izabrana vrsta podloge ne postoji ili nije aktivna."];
        }

        if (request.CourtTypeId != changedFrom?.CourtTypeId
            && !await ReferenceChecks.IsActiveAsync<CourtType>(Context, request.CourtTypeId, cancellationToken))
        {
            errors["courtTypeId"] = ["Izabrani tip terena ne postoji ili nije aktivan."];
        }
    }
}
