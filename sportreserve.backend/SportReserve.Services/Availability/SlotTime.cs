namespace SportReserve.Services.Availability;

// Jedan termin iz rasporeda: lokalno vrijeme objekta i isti trenuci u UTC.
public sealed record SlotTime(TimeOnly Start, TimeOnly End, DateTime StartUtc, DateTime EndUtc);
