using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[ApiController]
[Route("admin/reservations")]
[Authorize(Roles = AppRoles.Admin)]
public class AdminReservationsController(IAdminReservationService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<ReservationResponse>>> Get(
        [FromQuery] ReservationSearchObject search, CancellationToken cancellationToken) =>
        await service.GetPagedAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public async Task<ActionResult<ReservationDetailsResponse>> GetById(int id, CancellationToken cancellationToken) =>
        await service.GetByIdAsync(id, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public async Task<ActionResult<ReservationDetailsResponse>> Cancel(
        int id, AdminReservationCancelRequest request, CancellationToken cancellationToken) =>
        await service.CancelAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/status")]
    public async Task<ActionResult<ReservationDetailsResponse>> ChangeStatus(
        int id, ReservationStatusChangeRequest request, CancellationToken cancellationToken) =>
        await service.ChangeStatusAsync(id, request, cancellationToken);
}
