using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using RabbitMQ.Client;
using SportReserve.Services.Configuration;

namespace SportReserve.Services.Messaging;

// Jedna konekcija po procesu, otvorena pri startu. Prekid poslije toga rješava automatski oporavak u RabbitMQ.Client.
public sealed class RabbitMqConnection(
    IOptions<RabbitMqOptions> options,
    ILogger<RabbitMqConnection> logger) : IAsyncDisposable
{
    private IConnection? _connection;

    // Redove deklarišu i API i Worker, jer poruka objavljena prije nego što red postoji ne bi nikome stigla.
    public async Task<bool> OpenAsync(string clientName, CancellationToken cancellationToken)
    {
        _connection = await RabbitMqConnector.ConnectAsync(options.Value, clientName, logger, cancellationToken);
        if (_connection is null)
        {
            return false;
        }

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

    public async ValueTask DisposeAsync()
    {
        if (_connection is not null)
        {
            await _connection.DisposeAsync();
        }
    }
}
