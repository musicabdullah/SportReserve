using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Sedmični raspored jednog terena: GET /court-schedules?courtId=<id>.
[Route("court-schedules")]
[Authorize(Roles = AppRoles.Admin)]
public class CourtSchedulesController(
    ICRUDService<CourtScheduleResponse, CourtScheduleSearchObject, CourtScheduleRequest, CourtScheduleRequest> service)
    : BaseCRUDController<CourtScheduleResponse, CourtScheduleSearchObject, CourtScheduleRequest, CourtScheduleRequest>(service);
