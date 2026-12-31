using SportReserve.Model.Responses;

namespace SportReserve.Model.Exceptions;

// Konflikt s aktivnim rezervacijama koje korisnik mora vidjeti da bi ih prvo riješio (npr. blokada preko rezervacije).
public class ReservationConflictException(string message, IReadOnlyList<AffectedReservationResponse> reservations)
    : ConflictException(message)
{
    public IReadOnlyList<AffectedReservationResponse> Reservations { get; } = reservations;
}
