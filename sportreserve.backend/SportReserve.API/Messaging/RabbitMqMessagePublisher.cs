using System.Text.Json;
using RabbitMQ.Client;
using SportReserve.Model.Messages;
using SportReserve.Services.Messaging;

namespace SportReserve.API.Messaging;

public class RabbitMqMessagePublisher(
    RabbitMqConnection connection,
    ILogger<RabbitMqMessagePublisher> logger) : IMessagePublisher
{
    private static readonly TimeSpan PublishTimeout = TimeSpan.FromSeconds(5);

    // Uz potvrde brokera BasicPublishAsync završi tek kad broker preuzme poruku, a baci izuzetak ako red ne postoji.
    private static readonly CreateChannelOptions ConfirmedChannel = new(
        publisherConfirmationsEnabled: true,
        publisherConfirmationTrackingEnabled: true);

    public async Task PublishAsync(EmailRequested message)
    {
        try
        {
            using var timeout = new CancellationTokenSource(PublishTimeout);
            await using var channel = await connection.CreateChannelAsync(ConfirmedChannel, timeout.Token);
            var properties = new BasicProperties
            {
                MessageId = message.MessageId.ToString(),
                ContentType = "application/json",
                Persistent = true,
            };

            await channel.BasicPublishAsync(
                exchange: string.Empty,
                routingKey: QueueNames.Email,
                mandatory: true,
                basicProperties: properties,
                body: JsonSerializer.SerializeToUtf8Bytes(message),
                cancellationToken: timeout.Token);

            logger.LogInformation("Objavljena poruka {MessageId}: {EmailType} za korisnika {UserId}.",
                message.MessageId, message.Type, message.UserId);
        }
        catch (Exception exception)
        {
            logger.LogError(exception, "Poruka {MessageId} nije objavljena: {EmailType} za korisnika {UserId}, rezervacija {ReservationId}.",
                message.MessageId, message.Type, message.UserId, message.ReservationId);
        }
    }
}
