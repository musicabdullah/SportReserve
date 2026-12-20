using System.Data.Common;
using System.Text;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using SportReserve.Model.Enums;
using SportReserve.Model.Messages;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Auth;
using SportReserve.Worker.Consumers;
using SportReserve.Worker.Emails;

namespace SportReserve.Tests.Emails;

public sealed class EmailMessageHandlerTests : IAsyncLifetime
{
    private const string ResetCode = "012345";

    private readonly FakeEmailSender _sender = new();
    private readonly InstantTimeProvider _time = new();
    private readonly DatabaseOutage _outage = new();
    private SqliteTestDatabase _database = null!;
    private ServiceProvider _services = null!;
    private EmailMessageHandler _handler = null!;
    private int _userId;

    public async Task InitializeAsync()
    {
        _database = await SqliteTestDatabase.CreateAsync();
        await using var context = _database.CreateContext();
        _userId = await context.Users.Where(user => user.Username == "mobile").Select(user => user.Id).SingleAsync();

        _services = new ServiceCollection()
            .AddDbContext<SportReserveDbContext>(options =>
            {
                _database.Configure(options);
                options.AddInterceptors(_outage);
            })
            .Configure<ReservationOptions>(options => options.TimeZone = "Europe/Sarajevo")
            .AddScoped<EmailContentBuilder>()
            .BuildServiceProvider();
        _handler = new EmailMessageHandler(
            _services.GetRequiredService<IServiceScopeFactory>(), _sender, _time, NullLogger<EmailMessageHandler>.Instance);
    }

    public async Task DisposeAsync()
    {
        await _services.DisposeAsync();
        await _database.DisposeAsync();
    }

    [Fact]
    public async Task Success_SendsToAddressFromDatabaseAndMarksSent()
    {
        Assert.True(await HandleAsync(ResetMessage()));

        var (recipient, content) = Assert.Single(_sender.Sent);
        Assert.Equal("mobile@example.com", recipient);
        Assert.Contains(ResetCode, content.Body);

        var notification = await SingleNotificationAsync();
        Assert.Equal(EmailStatus.Sent, notification.Status);
        Assert.Equal(1, notification.Attempts);
        Assert.Equal("mobile@example.com", notification.RecipientEmail);
        Assert.NotNull(notification.SentAt);
        Assert.Null(notification.Error);
    }

    [Fact]
    public async Task RepeatedMessage_IsNotSentAgain()
    {
        var message = ResetMessage();

        Assert.True(await HandleAsync(message));
        Assert.True(await HandleAsync(message));

        Assert.Single(_sender.Sent);
        Assert.Equal(1, (await SingleNotificationAsync()).Attempts);
    }

    [Fact]
    public async Task TemporaryFailure_IsRetriedUntilSent()
    {
        _sender.FailuresLeft = 2;

        Assert.True(await HandleAsync(ResetMessage()));

        var notification = await SingleNotificationAsync();
        Assert.Equal(EmailStatus.Sent, notification.Status);
        Assert.Equal(3, notification.Attempts);
        Assert.Null(notification.Error);
        Assert.Equal([1, 2], _time.DelaysInSeconds);
    }

    [Fact]
    public async Task PermanentFailure_IsMarkedFailedAndRejected()
    {
        _sender.FailuresLeft = int.MaxValue;
        _sender.Error = new string('x', 1500);

        Assert.False(await HandleAsync(ResetMessage()));

        var notification = await SingleNotificationAsync();
        Assert.Equal(EmailStatus.Failed, notification.Status);
        Assert.Equal(5, notification.Attempts);
        Assert.Equal(new string('x', 1000), notification.Error);
        Assert.Null(notification.SentAt);
        Assert.Equal([1, 2, 4, 8], _time.DelaysInSeconds);
    }

    [Fact]
    public async Task FailedMessage_ReturnedFromDeadLetterQueue_IsSent()
    {
        var message = ResetMessage();
        _sender.FailuresLeft = 5;
        Assert.False(await HandleAsync(message));

        Assert.True(await HandleAsync(message));

        var notification = await SingleNotificationAsync();
        Assert.Equal(EmailStatus.Sent, notification.Status);
        Assert.Equal(6, notification.Attempts);
        Assert.Null(notification.Error);
    }

    [Theory]
    [InlineData("SELECT")]
    [InlineData("INSERT")]
    public async Task DatabaseOutageBeforeSending_IsRetried(string command)
    {
        _outage.Start(command, failures: 2);

        Assert.True(await HandleAsync(ResetMessage()));

        Assert.Single(_sender.Sent);
        Assert.Equal([1, 2], _time.DelaysInSeconds);
        Assert.Equal(EmailStatus.Sent, (await SingleNotificationAsync()).Status);
    }

    [Fact]
    public async Task LongDatabaseOutage_FailsWithoutSending()
    {
        _outage.Start("SELECT", failures: int.MaxValue);

        await Assert.ThrowsAsync<IOException>(() => HandleAsync(ResetMessage()));

        Assert.Empty(_sender.Sent);
        Assert.Equal([1, 2, 4, 8], _time.DelaysInSeconds);
    }

    [Fact]
    public async Task DatabaseOutageAfterSending_DoesNotSendAgain()
    {
        _outage.Start("UPDATE", failures: int.MaxValue);

        await Assert.ThrowsAsync<DbUpdateException>(() => HandleAsync(ResetMessage()));

        Assert.Single(_sender.Sent);
    }

    [Fact]
    public async Task ShutdownWhileWaiting_LeavesMessageUnfinished()
    {
        using var shutdown = new CancellationTokenSource();
        _sender.FailuresLeft = int.MaxValue;
        _time.OnDelay = shutdown.Cancel;

        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => HandleAsync(ResetMessage(), shutdown.Token));

        var notification = await SingleNotificationAsync();
        Assert.Equal(EmailStatus.Pending, notification.Status);
        Assert.Equal(1, notification.Attempts);
    }

    [Fact]
    public async Task ShutdownWhileSending_DoesNotWaitForSmtp()
    {
        using var shutdown = new CancellationTokenSource();
        _sender.OnSend = () =>
        {
            shutdown.Cancel();
            return new TaskCompletionSource().Task;
        };

        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => HandleAsync(ResetMessage(), shutdown.Token));

        Assert.Equal(EmailStatus.Pending, (await SingleNotificationAsync()).Status);
    }

    [Theory]
    [InlineData("nije json")]
    [InlineData("null")]
    [InlineData("{}")]
    [InlineData("""{"MessageId":"00000000-0000-0000-0000-000000000000","Type":1,"UserId":1,"ResetCode":"012345"}""")]
    [InlineData("""{"MessageId":"7d8f5a53-0f53-4b8e-9f0f-0c3c9d1f2a10","Type":99,"UserId":1}""")]
    public async Task InvalidMessage_IsRejected(string json) =>
        await AssertRejectedAsync(Encoding.UTF8.GetBytes(json));

    [Fact]
    public async Task MessageWithMissingData_IsRejected()
    {
        EmailRequested[] messages =
        [
            ResetMessage() with { ResetCode = null },
            ResetMessage() with { UserId = int.MaxValue },
            ResetMessage() with { Type = EmailType.ReservationConfirmed },
            ResetMessage() with { Type = EmailType.ReservationCancelled, ReservationId = int.MaxValue },
        ];

        foreach (var message in messages)
        {
            await AssertRejectedAsync(JsonSerializer.SerializeToUtf8Bytes(message));
        }
    }

    private async Task AssertRejectedAsync(byte[] body)
    {
        Assert.False(await _handler.HandleAsync(body, CancellationToken.None));

        Assert.Empty(_sender.Sent);
        await using var context = _database.CreateContext();
        Assert.False(await context.EmailNotifications.AnyAsync());
    }

    private EmailRequested ResetMessage() => new()
    {
        MessageId = Guid.NewGuid(),
        Type = EmailType.PasswordReset,
        UserId = _userId,
        ResetCode = ResetCode,
    };

    private Task<bool> HandleAsync(EmailRequested message, CancellationToken cancellationToken = default) =>
        _handler.HandleAsync(JsonSerializer.SerializeToUtf8Bytes(message), cancellationToken);

    private async Task<EmailNotification> SingleNotificationAsync()
    {
        await using var context = _database.CreateContext();
        return await context.EmailNotifications.SingleAsync();
    }

    private sealed class FakeEmailSender : IEmailSender
    {
        public int FailuresLeft { get; set; }
        public string Error { get; set; } = "SMTP server nije dostupan.";
        public Func<Task>? OnSend { get; set; }
        public List<(string Recipient, EmailContent Content)> Sent { get; } = [];

        public Task SendAsync(
            string recipientEmail, string recipientName, EmailContent content, CancellationToken cancellationToken)
        {
            if (FailuresLeft > 0)
            {
                FailuresLeft--;
                throw new IOException(Error);
            }

            if (OnSend is not null)
            {
                return OnSend();
            }

            Sent.Add((recipientEmail, content));
            return Task.CompletedTask;
        }
    }

    // Baza koja zadani broj puta odbije komandu koja počinje zadanom riječi.
    private sealed class DatabaseOutage : DbCommandInterceptor
    {
        private string _command = string.Empty;
        private int _failuresLeft;

        public void Start(string command, int failures) => (_command, _failuresLeft) = (command, failures);

        public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(
            DbCommand command,
            CommandEventData eventData,
            InterceptionResult<DbDataReader> result,
            CancellationToken cancellationToken = default)
        {
            if (_failuresLeft > 0 && command.CommandText.StartsWith(_command, StringComparison.Ordinal))
            {
                _failuresLeft--;
                throw new IOException("Baza nije dostupna.");
            }

            return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
        }
    }

    // Bilježi trajanje čekanja i odmah ga završi, da test ponavljanja ne traje 15 sekundi.
    private sealed class InstantTimeProvider : TimeProvider
    {
        public List<double> DelaysInSeconds { get; } = [];
        public Action? OnDelay { get; set; }

        public override ITimer CreateTimer(TimerCallback callback, object? state, TimeSpan dueTime, TimeSpan period)
        {
            DelaysInSeconds.Add(dueTime.TotalSeconds);
            if (OnDelay is null)
            {
                return base.CreateTimer(callback, state, TimeSpan.Zero, period);
            }

            OnDelay();
            return base.CreateTimer(callback, state, Timeout.InfiniteTimeSpan, period);
        }
    }
}
