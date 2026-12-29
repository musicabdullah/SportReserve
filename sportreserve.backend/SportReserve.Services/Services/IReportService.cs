using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;

namespace SportReserve.Services.Services;

public interface IReportService
{
    Task<ReservationsBySportReportResponse> GetReservationsBySportAsync(
        ReportSearchObject search, CancellationToken cancellationToken);

    Task<ValueByFacilityReportResponse> GetValueByFacilityAsync(ReportSearchObject search, CancellationToken cancellationToken);
}
