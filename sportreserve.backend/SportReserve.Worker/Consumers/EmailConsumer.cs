using RabbitMQ.Client;
using RabbitMQ.Client.Events;
using SportReserve.Model.Messages;
using SportReserve.Services.Messaging;

namespace SportReserve.Worker.Consumers;

// Prima poruke iz reda email, jednu po jednu. Poruka bez potvrde (npr. pri gašenju) ostaje u redu i stiže ponovo.
public class EmailConsumer(
    RabbitMqConnection connection,
    EmailMessageHandler handler,
    ILogger<EmailConsumer> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await using var channel = await connection.CreateChannelAsync(channelOptions: null, stoppingToken);
        await channel.BasicQosAsync(prefetchSize: 0, prefetchCount: 1, global: false, stoppingToken);

        var consumer = new AsyncEventingBasicConsumer(channel);
        consumer.ReceivedAsync += (_, delivery) => ProcessAsync(channel, delivery, stoppingToken);
        await channel.BasicConsumeAsync(QueueNames.Email, autoAck: false, consumer, stoppingToken);
        logger.LogInformation("Slušam red {Queue}.", QueueNames.Email);

        await Task.Delay(Timeout.Infinite, stoppingToken);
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
}
