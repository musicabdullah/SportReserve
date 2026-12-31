using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Blokada preko aktivne rezervacije vraća 409 s listom pogođenih rezervacija u polju "reservations".
[Route("court-blocks")]
[Authorize(Roles = AppRoles.Admin)]
public class CourtBlocksController(
    ICRUDService<CourtBlockResponse, CourtBlockSearchObject, CourtBlockRequest, CourtBlockRequest> service)
    : BaseCRUDController<CourtBlockResponse, CourtBlockSearchObject, CourtBlockRequest, CourtBlockRequest>(service);
