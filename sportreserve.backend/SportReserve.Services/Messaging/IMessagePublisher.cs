using SportReserve.Model.Messages;

namespace SportReserve.Services.Messaging;

public interface IMessagePublisher
{
    // Zove se tek poslije uspješnog upisa u bazu. Ne baca izuzetak: promjena je već sačuvana, pa se neuspjela objava samo loguje.
    Task PublishAsync(EmailRequested message);
}
