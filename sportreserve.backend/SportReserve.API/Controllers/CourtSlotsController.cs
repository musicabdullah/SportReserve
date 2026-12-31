using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Responses;
using SportReserve.Services.Availability;

namespace SportReserve.API.Controllers;

// Poseban controller jer je CourtsController samo za admina, a termine vidi svaki prijavljeni korisnik.
[ApiController]
[Route("courts/{courtId:int}/slots")]
[Authorize]
public class CourtSlotsController(IAvailabilityService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<IReadOnlyList<SlotResponse>>> Get(
        int courtId, [FromQuery] DateOnly? date, CancellationToken cancellationToken) =>
        Ok(await service.GetSlotsAsync(courtId, date, cancellationToken));
}
