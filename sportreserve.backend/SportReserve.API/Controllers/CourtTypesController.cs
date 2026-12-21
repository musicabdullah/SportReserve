using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[Route("court-types")]
public class CourtTypesController(CourtTypeService service)
    : BaseReferenceController<ReferenceResponse, ReferenceSearchObject, ReferenceRequest, ReferenceRequest>(service);
