using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Upravljanje objektima je samo za administratora, i čitanje: mobilna koristi /facilities/public.
[Route("facilities")]
[Authorize(Roles = AppRoles.Admin)]
public class FacilitiesController(ICRUDService<FacilityResponse, FacilitySearchObject, FacilityRequest, FacilityRequest> service)
    : BaseCRUDController<FacilityResponse, FacilitySearchObject, FacilityRequest, FacilityRequest>(service);
