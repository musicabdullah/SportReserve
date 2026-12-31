using RabbitMQ.Client;
using RabbitMQ.Client.Events;
using SportReserve.Model.Messages;
using SportReserve.Services.Messaging;

namespace SportReserve.Worker.Consumers;

// Prima poruke iz reda email, jednu po jednu. Poruka bez potvrde (npr. pri gašenju) ostaje u redu i stiže ponovo.
// Ako prestane slušati dok veza s brokerom radi, baca izuzetak: host se gasi, a Docker ga ponovo pokreće.
public class EmailConsumer(
    RabbitMqConnection connection,
    EmailMessageHandler handler,
    ILogger<EmailConsumer> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await using var channel = await connection.CreateChannelAsync(channelOptions: null, stoppingToken);
        await channel.BasicQosAsync(prefetchSize: 0, prefetchCount: 1, global: false, stoppingToken);

        var stopReason = new TaskCompletionSource<string>(TaskCreationOptions.RunContinuationsAsynchronously);
        channel.ChannelShutdownAsync += (_, args) =>
        {
            // Prekid cijele veze zatvara i kanal, ali njega vraća automatski oporavak.
            if (connection.IsOpen)
            {
                stopReason.TrySetResult($"kanal je zatvoren ({args.ReplyCode} {args.ReplyText})");
            }

            return Task.CompletedTask;
        };

        var consumer = new CancellableConsumer(channel, () => stopReason.TrySetResult("broker je otkazao slušanje, npr. zbog obrisanog reda"));
        consumer.ReceivedAsync += (_, delivery) => ProcessAsync(channel, delivery, stoppingToken);
        await channel.BasicConsumeAsync(QueueNames.Email, autoAck: false, consumer, stoppingToken);
        logger.LogInformation("Slušam red {Queue}.", QueueNames.Email);

        var reason = await stopReason.Task.WaitAsync(stoppingToken);
        throw new InvalidOperationException($"Worker više ne sluša red {QueueNames.Email}: {reason}.");
    }

    private async Task ProcessAsync(IChannel channel, BasicDeliverEventArgs delivery, CancellationToken stoppingToken)
    {
        var messageId = delivery.BasicProperties.MessageId;
        var isHandled = false;
        try
        {
            isHandled = await handler.HandleAsync(delivery.Body, stoppingToken);
        }
        catch (Exception exception) when (stoppingToken.IsCancellationRequested)
        {
            logger.LogInformation("Worker se gasi, poruka {MessageId} ostaje u redu ({Error}).", messageId, exception.Message);
            return;
        }
        catch (Exception exception)
        {
            logger.LogError(exception, "Obrada poruke {MessageId} nije uspjela, ide u {Queue}.",
                messageId, QueueNames.EmailDeadLetter);
        }

        try
        {
            if (isHandled)
            {
                await channel.BasicAckAsync(delivery.DeliveryTag, multiple: false, stoppingToken);
            }
            else
            {
                await channel.BasicNackAsync(delivery.DeliveryTag, multiple: false, requeue: false, stoppingToken);
            }
        }
        catch (Exception exception)
        {
            logger.LogWarning(exception, "Ishod poruke {MessageId} nije javljen brokeru, poruka će stići ponovo.", messageId);
        }
    }

    // Događaj UnregisteredAsync se javlja i pri prekidu veze, a ova metoda samo kad broker otkaže slušanje.
    private sealed class CancellableConsumer(IChannel channel, Action onCancelled) : AsyncEventingBasicConsumer(channel)
    {
        public override async Task HandleBasicCancelAsync(string consumerTag, CancellationToken cancellationToken = default)
        {
            await base.HandleBasicCancelAsync(consumerTag, cancellationToken);
            onCancelled();
        }
    }
}
