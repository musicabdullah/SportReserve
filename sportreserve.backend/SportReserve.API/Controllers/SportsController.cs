using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[Route("sports")]
public class SportsController(ICRUDService<SportResponse, ReferenceSearchObject, SportRequest, SportRequest> service)
    : BaseReferenceController<SportResponse, ReferenceSearchObject, SportRequest, SportRequest>(service);
