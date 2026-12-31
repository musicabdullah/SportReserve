namespace SportReserve.Worker.Emails;

public interface IEmailSender
{
    Task SendAsync(string recipientEmail, string recipientName, EmailContent content, CancellationToken cancellationToken);
}
