using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("admin/reports")]
[Authorize(Roles = AppRoles.Admin)]
public class ReportsController(IReportService service) : ControllerBase
{
    [HttpGet("reservations-by-sport")]
    public async Task<ActionResult<ReservationsBySportReportResponse>> GetReservationsBySport(
        [FromQuery] ReportSearchObject search, CancellationToken cancellationToken) =>
        await service.GetReservationsBySportAsync(search, cancellationToken);

    [HttpGet("value-by-facility")]
    public async Task<ActionResult<ValueByFacilityReportResponse>> GetValueByFacility(
        [FromQuery] ReportSearchObject search, CancellationToken cancellationToken) =>
        await service.GetValueByFacilityAsync(search, cancellationToken);
}
