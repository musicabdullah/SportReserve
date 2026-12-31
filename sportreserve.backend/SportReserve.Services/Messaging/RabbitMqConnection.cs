using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using RabbitMQ.Client;
using RabbitMQ.Client.Events;
using SportReserve.Services.Configuration;

namespace SportReserve.Services.Messaging;

// Jedna konekcija po procesu, otvorena pri startu. Prekid poslije toga rješava automatski oporavak u RabbitMQ.Client,
// a ovdje se samo bilježi u log.
public sealed class RabbitMqConnection(
    IOptions<RabbitMqOptions> options,
    ILogger<RabbitMqConnection> logger) : IAsyncDisposable
{
    private IConnection? _connection;

    public bool IsOpen => _connection is { IsOpen: true };

    // Redove deklarišu i API i Worker, jer poruka objavljena prije nego što red postoji ne bi nikome stigla.
    public async Task<bool> OpenAsync(string clientName, CancellationToken cancellationToken)
    {
        _connection = await RabbitMqConnector.ConnectAsync(options.Value, clientName, logger, cancellationToken);
        if (_connection is null)
        {
            return false;
        }

        _connection.ConnectionShutdownAsync += OnShutdownAsync;
        _connection.RecoverySucceededAsync += OnRecoveredAsync;
        _connection.ConnectionRecoveryErrorAsync += OnRecoveryFailedAsync;

        await using var channel = await _connection.CreateChannelAsync(cancellationToken: cancellationToken);
        await MessagingTopology.DeclareAsync(channel, cancellationToken);
        logger.LogInformation("Redovi deklarisani: {Queues}.", string.Join(", ", MessagingTopology.Queues));
        return true;
    }

    public Task<IChannel> CreateChannelAsync(CreateChannelOptions? channelOptions, CancellationToken cancellationToken)
    {
        var connection = _connection ?? throw new InvalidOperationException("RabbitMQ konekcija nije otvorena.");
        return connection.CreateChannelAsync(channelOptions, cancellationToken);
    }

    private Task OnShutdownAsync(object sender, ShutdownEventArgs args)
    {
        if (args.Initiator != ShutdownInitiator.Application)
        {
            logger.LogWarning("Veza s RabbitMQ je prekinuta ({ReplyCode} {ReplyText}), oporavak je automatski.",
                args.ReplyCode, args.ReplyText);
        }

        return Task.CompletedTask;
    }

    private Task OnRecoveredAsync(object sender, AsyncEventArgs args)
    {
        logger.LogInformation("Veza s RabbitMQ je ponovo uspostavljena.");
        return Task.CompletedTask;
    }

    private Task OnRecoveryFailedAsync(object sender, ConnectionRecoveryErrorEventArgs args)
    {
        logger.LogWarning("Oporavak veze s RabbitMQ nije uspio, pokušavam ponovo: {Error}",
            args.Exception.InnerException?.Message ?? args.Exception.Message);
        return Task.CompletedTask;
    }

    public async ValueTask DisposeAsync()
    {
        if (_connection is not null)
        {
            await _connection.DisposeAsync();
        }
    }
}
