using RabbitMQ.Client;
using SportReserve.Model.Messages;

namespace SportReserve.Services.Messaging;

// Redovi su trajni. Odbijena poruka iz reda email ide kroz default exchange u email.dlq.
// Argumenti postojećeg reda se ne mogu promijeniti redeklaracijom: promjena traži brisanje reda.
public static class MessagingTopology
{
    public static IReadOnlyList<string> Queues { get; } = [QueueNames.Email, QueueNames.EmailDeadLetter];

    public static async Task DeclareAsync(IChannel channel, CancellationToken cancellationToken)
    {
        await channel.QueueDeclareAsync(
            queue: QueueNames.EmailDeadLetter,
            durable: true,
            exclusive: false,
            autoDelete: false,
            cancellationToken: cancellationToken);

        await channel.QueueDeclareAsync(
            queue: QueueNames.Email,
            durable: true,
            exclusive: false,
            autoDelete: false,
            arguments: new Dictionary<string, object?>
            {
                ["x-dead-letter-exchange"] = string.Empty,
                ["x-dead-letter-routing-key"] = QueueNames.EmailDeadLetter,
            },
            cancellationToken: cancellationToken);
    }
}
