using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;

namespace SportReserve.Services.Availability;

public class AvailabilityService(SportReserveDbContext context, IOptions<ReservationOptions> options) : IAvailabilityService
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    public async Task<IReadOnlyList<SlotResponse>> GetSlotsAsync(int courtId, DateOnly? date, CancellationToken cancellationToken)
    {
        if (date is not { } day)
        {
            throw new ValidationException(
                ValidationException.DefaultMessage, new Dictionary<string, string[]> { ["date"] = ["Datum je obavezan."] });
        }

        var nowUtc = DateTime.UtcNow;
        SlotCalculator.ValidateDate(day, nowUtc, _timeZone);

        var court = await context.Courts
            .AsNoTracking()
            .Include(court => court.SportsFacility)
            .Include(court => court.Schedules)
            .FirstOrDefaultAsync(court => court.Id == courtId, cancellationToken)
            ?? throw new NotFoundException("Teren ne postoji.");

        var blocks = await context.CourtBlocks
            .AsNoTracking()
            .Where(block => block.CourtId == courtId && block.Date == day)
            .ToListAsync(cancellationToken);

        // Lokalna ponoć u ovoj zoni uvijek postoji (prelaz na ljetno i zimsko vrijeme je u 02:00 i 03:00).
        var dayStartUtc = TimeZoneInfo.ConvertTimeToUtc(day.ToDateTime(TimeOnly.MinValue), _timeZone);
        var dayEndUtc = TimeZoneInfo.ConvertTimeToUtc(day.AddDays(1).ToDateTime(TimeOnly.MinValue), _timeZone);
        var reservations = await context.Reservations
            .AsNoTracking()
            .Where(reservation => reservation.CourtId == courtId
                && reservation.HoldsSlot
                && reservation.StartUtc < dayEndUtc
                && dayStartUtc < reservation.EndUtc)
            .ToListAsync(cancellationToken);

        return SlotCalculator.GetSlots(court, day, blocks, reservations, _timeZone, nowUtc);
    }
}
