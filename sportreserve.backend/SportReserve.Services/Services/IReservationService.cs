using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

// Rezervacije prijavljenog korisnika: vidi i mijenja samo svoje.
public interface IReservationService
{
    Task<ReservationDetailsResponse> HoldAsync(ReservationHoldRequest request, CancellationToken cancellationToken);

    Task<ReservationDetailsResponse> ConfirmAsync(int id, ReservationConfirmRequest request, CancellationToken cancellationToken);

    Task<ReservationDetailsResponse> CancelAsync(int id, ReservationCancelRequest request, CancellationToken cancellationToken);

    Task<PagedResult<ReservationResponse>> GetPagedAsync(MyReservationSearchObject search, CancellationToken cancellationToken);

    Task<ReservationDetailsResponse> GetByIdAsync(int id, CancellationToken cancellationToken);
}
