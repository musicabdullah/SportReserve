using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IAdminReservationService
{
    Task<PagedResult<ReservationResponse>> GetPagedAsync(ReservationSearchObject search, CancellationToken cancellationToken);

    Task<ReservationDetailsResponse> GetByIdAsync(int id, CancellationToken cancellationToken);

    Task<ReservationDetailsResponse> CancelAsync(int id, AdminReservationCancelRequest request, CancellationToken cancellationToken);

    Task<ReservationDetailsResponse> ChangeStatusAsync(int id, ReservationStatusChangeRequest request, CancellationToken cancellationToken);
}
