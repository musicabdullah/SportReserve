using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Rezervacije prijavljenog korisnika (mobilna). Administrator ne rezerviše, on radi kroz /admin/reservations.
[ApiController]
[Route("reservations")]
[Authorize(Roles = AppRoles.User)]
public class ReservationsController(IReservationService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<ReservationResponse>>> Get(
        [FromQuery] MyReservationSearchObject search, CancellationToken cancellationToken) =>
        await service.GetPagedAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public async Task<ActionResult<ReservationDetailsResponse>> GetById(int id, CancellationToken cancellationToken) =>
        await service.GetByIdAsync(id, cancellationToken);

    // Zadržava termin: rezervacija nastaje na čekanju i potvrđuje se u roku.
    [HttpPost]
    [ProducesResponseType(StatusCodes.Status201Created)]
    public async Task<ActionResult<ReservationDetailsResponse>> Hold(
        ReservationHoldRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await service.HoldAsync(request, cancellationToken));

    [HttpPost("{id:int}/confirm")]
    public async Task<ActionResult<ReservationDetailsResponse>> Confirm(
        int id, ReservationConfirmRequest request, CancellationToken cancellationToken) =>
        await service.ConfirmAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public async Task<ActionResult<ReservationDetailsResponse>> Cancel(
        int id, ReservationCancelRequest request, CancellationToken cancellationToken) =>
        await service.CancelAsync(id, request, cancellationToken);
}
