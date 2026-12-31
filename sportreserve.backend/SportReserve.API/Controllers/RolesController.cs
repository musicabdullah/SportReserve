using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Constants;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

// Role vidi samo administrator, i za čitanje: mobilnoj aplikaciji ne trebaju.
[Route("roles")]
[Authorize(Roles = AppRoles.Admin)]
public class RolesController(ICRUDService<RoleResponse, ReferenceSearchObject, ReferenceRequest, ReferenceRequest> service)
    : BaseReferenceController<RoleResponse, ReferenceSearchObject, ReferenceRequest, ReferenceRequest>(service);
