using SportReserve.Model.Responses;

namespace SportReserve.Services.Availability;

public interface IAvailabilityService
{
    Task<IReadOnlyList<SlotResponse>> GetSlotsAsync(int courtId, DateOnly? date, CancellationToken cancellationToken);
}
