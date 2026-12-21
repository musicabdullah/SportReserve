using System.ComponentModel.DataAnnotations;
using MapsterMapper;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using SportReserve.API.Controllers;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Services;

namespace SportReserve.Tests.Crud;

// Najmanji šifarnik nad postojećim entitetom City, samo da testovi provjere generički obrazac.
public record TestCityResponse(int Id, string Name, string PostalCode, bool IsActive);

public class TestCityRequest
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [StringLength(100, ErrorMessage = "Naziv može imati najviše 100 znakova.")]
    public string Name { get; set; } = string.Empty;

    [Required(ErrorMessage = "Poštanski broj je obavezan.")]
    [StringLength(10, ErrorMessage = "Poštanski broj može imati najviše 10 znakova.")]
    public string PostalCode { get; set; } = string.Empty;

    public bool IsActive { get; set; } = true;
}

public class TestCityService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<TestCityResponse, ReferenceSearchObject, City, TestCityRequest, TestCityRequest>(context, mapper, cache)
{
    protected override string NotFoundMessage => "Grad ne postoji.";

    protected override async Task BeforeDeleteAsync(City entity, CancellationToken cancellationToken) =>
        ThrowIfInUse(
            $"Grad {entity.Name}",
            ("korisnici", await Context.Users.CountAsync(user => user.CityId == entity.Id, cancellationToken)));
}

[Route("test-cities")]
public class TestCitiesController(ICRUDService<TestCityResponse, ReferenceSearchObject, TestCityRequest, TestCityRequest> service)
    : BaseCRUDController<TestCityResponse, ReferenceSearchObject, TestCityRequest, TestCityRequest>(service);
