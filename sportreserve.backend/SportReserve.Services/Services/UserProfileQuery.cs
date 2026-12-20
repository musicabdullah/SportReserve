using SportReserve.Model.Responses;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

internal static class UserProfileQuery
{
    // Projekcija, da se slika profila i hash lozinke ne čitaju iz baze.
    public static IQueryable<UserProfileResponse> SelectProfile(this IQueryable<User> users) =>
        users.Select(user => new UserProfileResponse(
            user.FirstName, user.LastName, user.Username, user.Email, user.Phone,
            user.City == null ? null : user.City.Name, user.Role.Name));
}
