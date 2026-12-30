using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

// PR-9: intervali istog terena i dana se ne preklapaju, a svaki ima mjesta bar za jedan termin.
public class CourtScheduleService(SportReserveDbContext context, IMapper mapper)
    : BaseCRUDService<CourtScheduleResponse, CourtScheduleSearchObject, CourtSchedule, CourtScheduleRequest, CourtScheduleRequest>(
        context, mapper)
{
    private static readonly string[] DayNames =
        ["nedjelja", "ponedjeljak", "utorak", "srijeda", "četvrtak", "petak", "subota"];

    protected override string NotFoundMessage => "Interval rasporeda ne postoji.";

    // Zaključan red terena: dva istovremena unosa ne mogu dati intervale koji se preklapaju, a trajanje termina se ne
    // može promijeniti između provjere i upisa.
    public override async Task<CourtScheduleResponse> InsertAsync(CourtScheduleRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = await Context.Database.BeginTransactionAsync(cancellationToken);
        await RowLocks.LockCourtAsync(Context, request.CourtId, cancellationToken);
        var result = await base.InsertAsync(request, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    public override async Task<CourtScheduleResponse> UpdateAsync(int id, CourtScheduleRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = await Context.Database.BeginTransactionAsync(cancellationToken);
        await RowLocks.LockCourtAsync(Context, request.CourtId, cancellationToken);
        var result = await base.UpdateAsync(id, request, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    // Npr. "ponedjeljak 08:00–12:00".
    internal static string Describe(CourtSchedule schedule) =>
        $"{DayNames[(int)schedule.DayOfWeek]} {schedule.StartTime:HH\\:mm}–{schedule.EndTime:HH\\:mm}";

    protected override IQueryable<CourtSchedule> AddFilter(IQueryable<CourtSchedule> query, CourtScheduleSearchObject search)
    {
        if (search.CourtId.HasValue)
        {
            var courtId = search.CourtId.Value;
            query = query.Where(schedule => schedule.CourtId == courtId);
        }

        return query;
    }

    // Sedmica počinje ponedjeljkom, a DayOfWeek počinje nedjeljom (0).
    protected override IQueryable<CourtSchedule> ApplyOrdering(IQueryable<CourtSchedule> query) =>
        query.OrderBy(schedule => schedule.DayOfWeek == DayOfWeek.Sunday ? 7 : (int)schedule.DayOfWeek)
            .ThenBy(schedule => schedule.StartTime)
            .ThenBy(schedule => schedule.Id);

    protected override Task BeforeInsertAsync(CourtSchedule entity, CourtScheduleRequest request, CancellationToken cancellationToken) =>
        ValidateAsync(entity.Id, request, cancellationToken);

    protected override Task BeforeUpdateAsync(CourtSchedule entity, CourtScheduleRequest request, CancellationToken cancellationToken) =>
        ValidateAsync(entity.Id, request, cancellationToken);

    // Pri unosu je scheduleId 0, pa se interval poredi sa svim intervalima terena; pri izmjeni ne i sa samim sobom.
    private async Task ValidateAsync(int scheduleId, CourtScheduleRequest request, CancellationToken cancellationToken)
    {
        var day = request.DayOfWeek!.Value;
        var start = request.StartTime!.Value;
        var end = request.EndTime!.Value;

        var slotDuration = await Context.Courts
            .Where(court => court.Id == request.CourtId)
            .Select(court => (int?)court.SlotDurationMinutes)
            .FirstOrDefaultAsync(cancellationToken);
        if (slotDuration is null)
        {
            ReferenceChecks.ThrowIfAny(new() { ["courtId"] = ["Izabrani teren ne postoji."] });
        }

        if ((end - start).TotalMinutes < slotDuration)
        {
            ReferenceChecks.ThrowIfAny(new()
            {
                ["endTime"] = [$"Interval mora trajati bar {slotDuration} minuta, koliko traje jedan termin ovog terena."],
            });
        }

        // Kraj jednog intervala smije biti početak drugog, pa se porede strogo manje.
        var overlapping = await Context.CourtSchedules
            .AsNoTracking()
            .Where(schedule => schedule.CourtId == request.CourtId
                && schedule.DayOfWeek == day
                && schedule.Id != scheduleId
                && schedule.StartTime < end
                && start < schedule.EndTime)
            .OrderBy(schedule => schedule.StartTime)
            .FirstOrDefaultAsync(cancellationToken);
        if (overlapping is not null)
        {
            ReferenceChecks.ThrowIfAny(new()
            {
                ["startTime"] =
                [
                    $"Interval se preklapa s postojećim intervalom {overlapping.StartTime:HH\\:mm}–{overlapping.EndTime:HH\\:mm} ({DayNames[(int)day]}).",
                ],
            });
        }
    }
}
