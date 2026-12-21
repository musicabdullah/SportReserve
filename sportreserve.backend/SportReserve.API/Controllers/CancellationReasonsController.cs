using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[Route("cancellation-reasons")]
public class CancellationReasonsController(CancellationReasonService service)
    : BaseReferenceController<ReferenceResponse, ReferenceSearchObject, ReferenceRequest, ReferenceRequest>(service);
