using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Tereni jednog objekta: GET /courts?sportsFacilityId=<id>. Mobilna vidi aktivne terene kroz detalj objekta.
[Route("courts")]
[Authorize(Roles = AppRoles.Admin)]
public class CourtsController(ICRUDService<CourtResponse, CourtSearchObject, CourtInsertRequest, CourtUpdateRequest> service)
    : BaseCRUDController<CourtResponse, CourtSearchObject, CourtInsertRequest, CourtUpdateRequest>(service);
