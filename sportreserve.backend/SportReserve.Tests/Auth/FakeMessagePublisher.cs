using System.Collections.Concurrent;
using SportReserve.Model.Messages;
using SportReserve.Services.Messaging;

namespace SportReserve.Tests.Auth;

public sealed class FakeMessagePublisher : IMessagePublisher
{
    private readonly ConcurrentQueue<EmailRequested> _messages = new();

    public IReadOnlyCollection<EmailRequested> Messages => _messages;

    public Task PublishAsync(EmailRequested message)
    {
        _messages.Enqueue(message);
        return Task.CompletedTask;
    }
}
