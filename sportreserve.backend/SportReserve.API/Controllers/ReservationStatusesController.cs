using Microsoft.AspNetCore.Mvc;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Services;

namespace SportReserve.API.Controllers;

[Route("reservation-statuses")]
public class ReservationStatusesController(ICRUDService<ReservationStatusResponse, ReferenceSearchObject, ReservationStatusRequest, ReservationStatusRequest> service)
    : BaseReferenceController<ReservationStatusResponse, ReferenceSearchObject, ReservationStatusRequest, ReservationStatusRequest>(service);
