using System.Linq.Expressions;
using SportReserve.Model.Responses;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

// Zajedničko za listu objekata, detalje i preporuke, da preporuka nikad ne vodi na objekat koji korisnik ne može otvoriti.
internal static class PublicFacilityProjections
{
    // Objekat bez aktivnog terena nema šta ponuditi, pa se ne prikazuje ni po ID-u.
    public static readonly Expression<Func<SportsFacility, bool>> IsPublic = facility =>
        facility.IsActive && facility.City.IsActive && facility.Courts.Any(court => court.IsActive);

    public static readonly Expression<Func<SportsFacility, PublicFacilityResponse>> List = facility => new PublicFacilityResponse(
        facility.Id,
        facility.Name,
        facility.City.Name,
        facility.Address,
        facility.Courts.Where(court => court.IsActive).OrderBy(court => court.Sport.Name).Select(court => court.Sport.Name).ToList(),
        facility.Courts.Count(court => court.IsActive),
        facility.Courts.Where(court => court.IsActive).Min(court => court.Price));
}
