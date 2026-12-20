using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Services.Database;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

public class UserService(SportReserveDbContext context, ICurrentUserService currentUser) : IUserService
{
    public async Task<UserProfileResponse> GetProfileAsync(CancellationToken cancellationToken) =>
        await context.Users
            .Where(user => user.Id == currentUser.UserId)
            .SelectProfile()
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Korisnik ne postoji.");
}
