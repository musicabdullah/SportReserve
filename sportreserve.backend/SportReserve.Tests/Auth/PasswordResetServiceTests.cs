using System.Data.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Logging.Abstractions;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;
using SportReserve.Services.Services;

namespace SportReserve.Tests.Auth;

public sealed class PasswordResetServiceTests : IAsyncLifetime
{
    private const string Email = "mobile@example.com";
    private const string NewPassword = "NovaLozinka1";

    private readonly FakeMessagePublisher _publisher = new();
    private SqliteTestDatabase _database = null!;

    public async Task InitializeAsync() => _database = await SqliteTestDatabase.CreateAsync();

    public async Task DisposeAsync() => await _database.DisposeAsync();

    [Fact]
    public async Task Forgot_StoresOnlyHashAndPublishesCode()
    {
        var code = await RequestCodeAsync();

        Assert.Matches("^[0-9]{6}$", code);
        var message = Assert.Single(_publisher.Messages);
        var stored = Assert.Single(await GetCodesAsync());
        Assert.Equal(EmailType.PasswordReset, message.Type);
        Assert.Equal(stored.UserId, message.UserId);
        Assert.NotEqual(Guid.Empty, message.MessageId);
        Assert.DoesNotContain(code, stored.CodeHash);
        Assert.DoesNotContain(code, stored.CodeSalt);
        Assert.True(PasswordHasher.Verify(code, stored.CodeHash, stored.CodeSalt));
        Assert.Equal(
            stored.CreatedAt.AddMinutes(PasswordResetRules.CodeValidMinutes), stored.ExpiresUtc, TimeSpan.FromSeconds(5));
    }

    [Theory]
    [InlineData("ne.postoji@example.com")]
    [InlineData("neaktivan@example.com")]
    public async Task Forgot_UnknownOrInactiveAccount_DoesNothing(string email)
    {
        await ForgotAsync(email);

        Assert.Empty(_publisher.Messages);
        Assert.Empty(await GetCodesAsync());
    }

    [Fact]
    public async Task Forgot_AgainTooSoon_KeepsTheFirstCode()
    {
        var code = await RequestCodeAsync();

        await ForgotAsync(Email);

        Assert.Single(_publisher.Messages);
        Assert.Single(await GetCodesAsync());
        await ResetAsync(code);
        await AssertPasswordAsync(NewPassword);
    }

    [Fact]
    public async Task Forgot_TooSoonAfterAttemptsAreSpent_DoesNotSendNewCode()
    {
        var code = await RequestCodeAsync();
        await FailAsync(code, PasswordResetRules.MaxFailedAttempts);

        await ForgotAsync(Email);

        Assert.Single(_publisher.Messages);
    }

    [Fact]
    public async Task Forgot_CompetingRequestCreatesCodeFirst_DoesNotSendAnother()
    {
        var interceptor = new BeforeTransactionInterceptor(() => ForgotAsync(Email));

        await ForgotAsync(Email, interceptor);

        Assert.True(interceptor.WasCalled);
        Assert.Single(_publisher.Messages);
        Assert.Single(await GetCodesAsync());
    }

    [Fact]
    public async Task Forgot_AfterTheDelay_ReplacesTheOldCode()
    {
        var oldCode = await RequestCodeAsync();
        await AgeCodesAsync(TimeSpan.FromSeconds(PasswordResetRules.NewCodeDelaySeconds + 1));

        var newCode = await RequestCodeAsync();

        Assert.Equal(2, _publisher.Messages.Count);
        var codes = await GetCodesAsync();
        Assert.NotNull(codes[0].InvalidatedAt);
        Assert.Null(codes[1].InvalidatedAt);
        if (oldCode != newCode)
        {
            await AssertRejectedAsync(oldCode);
        }

        await ResetAsync(newCode);
        await AssertPasswordAsync(NewPassword);
    }

    [Fact]
    public async Task Reset_ChangesPasswordAndUsesTheCodeOnce()
    {
        var code = await RequestCodeAsync();

        await ResetAsync(code);

        await AssertPasswordAsync(NewPassword);
        await using (var context = _database.CreateContext())
        {
            Assert.NotNull((await context.Users.SingleAsync(user => user.Email == Email)).ModifiedAt);
        }

        await Assert.ThrowsAsync<BusinessException>(() => ResetAsync(code, password: "DrugaLozinka2"));
        await AssertPasswordAsync(NewPassword);
    }

    [Fact]
    public async Task Reset_CorrectCodeAfterFourFailures_Succeeds()
    {
        var code = await RequestCodeAsync();
        await FailAsync(code, PasswordResetRules.MaxFailedAttempts - 1);

        await ResetAsync(code);

        await AssertPasswordAsync(NewPassword);
    }

    [Fact]
    public async Task Reset_SixthAttempt_IsRejectedEvenWithCorrectCode()
    {
        var code = await RequestCodeAsync();
        await FailAsync(code, PasswordResetRules.MaxFailedAttempts);

        await AssertRejectedAsync(code);

        Assert.Equal(PasswordResetRules.MaxFailedAttempts, Assert.Single(await GetCodesAsync()).FailedAttempts);
    }

    [Fact]
    public async Task Reset_ExpiredCode_IsRejected()
    {
        var code = await RequestCodeAsync();
        await AgeCodesAsync(TimeSpan.FromMinutes(PasswordResetRules.CodeValidMinutes));

        await AssertRejectedAsync(code);
    }

    [Fact]
    public async Task Reset_CodeOfAnotherUser_IsRejected()
    {
        var code = await RequestCodeAsync();

        await Assert.ThrowsAsync<BusinessException>(() => ResetAsync(code, email: "desktop@example.com"));

        await AssertPasswordAsync(SqliteTestDatabase.Password, "desktop@example.com");
    }

    [Fact]
    public async Task Reset_AccountDeactivatedAfterTheRequest_IsRejected()
    {
        var code = await RequestCodeAsync();
        await DeactivateAsync();

        await AssertRejectedAsync(code);
    }

    [Fact]
    public async Task Reset_AttemptsSpentDuringTheRequest_IsRejected() =>
        await AssertRejectedWhenChangedDuringResetAsync(context => context.PasswordResetCodes
            .ExecuteUpdateAsync(setters => setters.SetProperty(code => code.FailedAttempts, PasswordResetRules.MaxFailedAttempts)));

    [Fact]
    public async Task Reset_CodeUsedDuringTheRequest_IsRejected() =>
        await AssertRejectedWhenChangedDuringResetAsync(context => context.PasswordResetCodes
            .ExecuteUpdateAsync(setters => setters.SetProperty(code => code.InvalidatedAt, DateTime.UtcNow)));

    [Fact]
    public async Task Reset_AccountDeactivatedDuringTheRequest_DoesNotUseTheCode()
    {
        await AssertRejectedWhenChangedDuringResetAsync(_ => DeactivateAsync());

        Assert.Null(Assert.Single(await GetCodesAsync()).InvalidatedAt);
    }

    private async Task AssertRejectedWhenChangedDuringResetAsync(Func<SportReserveDbContext, Task> change)
    {
        var code = await RequestCodeAsync();
        var interceptor = new BeforeTransactionInterceptor(async () =>
        {
            await using var competing = _database.CreateContext();
            await change(competing);
        });

        await Assert.ThrowsAsync<BusinessException>(() => ResetAsync(code, interceptors: interceptor));

        Assert.True(interceptor.WasCalled);
        await AssertPasswordAsync(SqliteTestDatabase.Password);
    }

    private PasswordResetService CreateService(SportReserveDbContext context) =>
        new(context, _publisher, NullLogger<PasswordResetService>.Instance);

    private async Task ForgotAsync(string email, params IInterceptor[] interceptors)
    {
        await using var context = _database.CreateContext(interceptors);
        await CreateService(context).ForgotPasswordAsync(new ForgotPasswordRequest { Email = email }, CancellationToken.None);
    }

    private async Task<string> RequestCodeAsync()
    {
        await ForgotAsync(Email);
        return _publisher.Messages.Last().ResetCode!;
    }

    private async Task ResetAsync(
        string code, string email = Email, string password = NewPassword, params IInterceptor[] interceptors)
    {
        await using var context = _database.CreateContext(interceptors);
        await CreateService(context).ResetPasswordAsync(
            new ResetPasswordRequest { Email = email, Code = code, NewPassword = password, ConfirmPassword = password },
            CancellationToken.None);
    }

    private async Task FailAsync(string correctCode, int times)
    {
        var wrongCode = correctCode == "000000" ? "111111" : "000000";
        for (var attempt = 0; attempt < times; attempt++)
        {
            await Assert.ThrowsAsync<BusinessException>(() => ResetAsync(wrongCode));
        }
    }

    private async Task AssertRejectedAsync(string code)
    {
        await Assert.ThrowsAsync<BusinessException>(() => ResetAsync(code));
        await AssertPasswordAsync(SqliteTestDatabase.Password);
    }

    private async Task AssertPasswordAsync(string expected, string email = Email)
    {
        await using var context = _database.CreateContext();
        var user = await context.Users.SingleAsync(entity => entity.Email == email);
        Assert.True(PasswordHasher.Verify(expected, user.PasswordHash, user.PasswordSalt));
    }

    private async Task<List<PasswordResetCode>> GetCodesAsync()
    {
        await using var context = _database.CreateContext();
        return await context.PasswordResetCodes.OrderBy(code => code.Id).ToListAsync();
    }

    // Pomjera kodove u prošlost, umjesto da test čeka.
    private async Task AgeCodesAsync(TimeSpan age)
    {
        await using var context = _database.CreateContext();
        foreach (var code in await context.PasswordResetCodes.ToListAsync())
        {
            var createdAt = code.CreatedAt - age;
            var expiresUtc = code.ExpiresUtc - age;
            await context.PasswordResetCodes.Where(entity => entity.Id == code.Id).ExecuteUpdateAsync(setters => setters
                .SetProperty(entity => entity.CreatedAt, createdAt)
                .SetProperty(entity => entity.ExpiresUtc, expiresUtc));
        }
    }

    private async Task DeactivateAsync()
    {
        await using var context = _database.CreateContext();
        await context.Users.Where(user => user.Email == Email)
            .ExecuteUpdateAsync(setters => setters.SetProperty(user => user.IsActive, false));
    }

    // Drugi zahtjev mijenja podatke poslije provjere koda, a prije transakcije.
    private sealed class BeforeTransactionInterceptor(Func<Task> change) : DbTransactionInterceptor
    {
        public bool WasCalled { get; private set; }

        public override async ValueTask<InterceptionResult<DbTransaction>> TransactionStartingAsync(
            DbConnection connection, TransactionStartingEventData eventData, InterceptionResult<DbTransaction> result,
            CancellationToken cancellationToken = default)
        {
            WasCalled = true;
            await change();
            return result;
        }
    }
}
