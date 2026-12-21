using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[Route("cities")]
public class CitiesController(ICRUDService<CityResponse, ReferenceSearchObject, CityRequest, CityRequest> service)
    : BaseReferenceController<CityResponse, ReferenceSearchObject, CityRequest, CityRequest>(service);
