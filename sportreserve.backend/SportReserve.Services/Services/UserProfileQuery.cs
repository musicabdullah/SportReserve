using SportReserve.Model.Responses;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

internal static class UserProfileQuery
{
    // Projekcija, da se slika profila i hash lozinke ne čitaju iz baze. Broje se samo rezervacije koje su bile
    // potvrđene, iste koje korisnik vidi u "Moje rezervacije".
    public static IQueryable<UserProfileResponse> SelectProfile(this IQueryable<User> users, SportReserveDbContext context) =>
        users.Select(user => new UserProfileResponse(
            user.FirstName, user.LastName, user.Username, user.Email, user.Phone,
            user.City == null ? null : user.City.Name, user.Role.Name,
            user.CityId, user.CreatedAt,
            context.Reservations.Count(reservation => reservation.UserId == user.Id && reservation.ConfirmedAt != null),
            user.ProfileImage != null));
}
