using Microsoft.Extensions.Logging;
using RabbitMQ.Client;
using RabbitMQ.Client.Exceptions;
using SportReserve.Services.Configuration;

namespace SportReserve.Services.Messaging;

// RabbitMQ se u Dockeru diže paralelno s Workerom, pa se konekcija ponavlja dok broker ne postane dostupan.
public static class RabbitMqConnector
{
    private const int MaxAttempts = 10;
    private static readonly TimeSpan DelayBetweenAttempts = TimeSpan.FromSeconds(5);

    public static async Task<IConnection?> ConnectAsync(
        RabbitMqOptions options, string clientName, ILogger logger, CancellationToken cancellationToken)
    {
        var factory = new ConnectionFactory
        {
            HostName = options.Host,
            Port = options.Port,
            UserName = options.User,
            Password = options.Password,
            ClientProvidedName = clientName,
        };

        for (var attempt = 1; attempt <= MaxAttempts; attempt++)
        {
            try
            {
                var connection = await factory.CreateConnectionAsync(cancellationToken);
                logger.LogInformation("Spojen na RabbitMQ {Host}:{Port}.", options.Host, options.Port);
                return connection;
            }
            catch (BrokerUnreachableException exception)
            {
                logger.LogWarning("RabbitMQ nije dostupan (pokušaj {Attempt}/{MaxAttempts}): {Error}",
                    attempt, MaxAttempts, exception.InnerException?.Message ?? exception.Message);
            }

            if (attempt < MaxAttempts)
            {
                await Task.Delay(DelayBetweenAttempts, cancellationToken);
            }
        }

        return null;
    }
}
