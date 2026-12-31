using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using SportReserve.Services.Database;
using SportReserve.Services.Security;
using SportReserve.Services.Services;

namespace SportReserve.Tests.Auth;

public class TokenSessionServiceTests
{
    private static readonly TestCurrentUser CurrentUser = new(1, Guid.NewGuid(), DateTime.UtcNow.AddHours(1));

    [Theory]
    [InlineData("mobile", true)]
    [InlineData("neaktivan", false)]
    public async Task Session_IsValidOnlyForActiveUser(string username, bool expected)
    {
        await using var database = await SqliteTestDatabase.CreateAsync();
        await using var context = database.CreateContext();
        using var cache = new MemoryCache(new MemoryCacheOptions());
        var userId = await context.Users.Where(user => user.Username == username).Select(user => user.Id).SingleAsync();

        var isValid = await CreateService(context, cache).IsValidAsync(Guid.NewGuid(), userId, CancellationToken.None);

        Assert.Equal(expected, isValid);
    }

    [Fact]
    public async Task SecondLogout_WithSameToken_DoesNotFail()
    {
        await using var database = await SqliteTestDatabase.CreateAsync();
        using var cache = new MemoryCache(new MemoryCacheOptions());

        for (var i = 0; i < 2; i++)
        {
            await using var context = database.CreateContext();
            await CreateService(context, cache).RevokeCurrentAsync();
        }

        await using var check = database.CreateContext();
        Assert.Equal(1, await check.RevokedTokens.CountAsync(token => token.Jti == CurrentUser.TokenId));
    }

    [Fact]
    public async Task RevokedToken_StaysInvalidWithEmptyCache()
    {
        await using var database = await SqliteTestDatabase.CreateAsync();
        await using var context = database.CreateContext();
        using var cache = new MemoryCache(new MemoryCacheOptions());
        await CreateService(context, cache).RevokeCurrentAsync();

        // Kao poslije restarta API-ja: opoziv mora doći iz baze.
        using var emptyCache = new MemoryCache(new MemoryCacheOptions());
        Assert.False(await CreateService(context, emptyCache)
            .IsValidAsync(CurrentUser.TokenId, CurrentUser.UserId, CancellationToken.None));
    }

    private static TokenSessionService CreateService(SportReserveDbContext context, IMemoryCache cache) =>
        new(context, cache, CurrentUser, NullLogger<TokenSessionService>.Instance);

    private sealed record TestCurrentUser(int UserId, Guid TokenId, DateTime TokenExpiresUtc) : ICurrentUserService;
}
