using SportReserve.Model.Enums;

namespace SportReserve.Model.Responses;

public record SlotResponse(DateTime StartUtc, DateTime EndUtc, SlotStatus Status, decimal Price);
