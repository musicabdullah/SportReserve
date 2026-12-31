using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Services;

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
            .Include(court => court.SportsFacility.City)
            .Include(court => court.Schedules)
            .FirstOrDefaultAsync(court => court.Id == courtId, cancellationToken)
            ?? throw new NotFoundException("Teren ne postoji.");

        var blocks = await context.CourtBlocks
            .AsNoTracking()
            .Where(block => block.CourtId == courtId && block.Date == day)
            .ToListAsync(cancellationToken);

        var dayStartUtc = LocalDates.StartOfDayUtc(day, _timeZone);
        var dayEndUtc = LocalDates.StartOfDayUtc(day.AddDays(1), _timeZone);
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
