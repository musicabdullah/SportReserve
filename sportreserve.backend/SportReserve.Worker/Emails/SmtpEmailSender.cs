using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.Extensions.Options;
using MimeKit;
using SportReserve.Services.Configuration;

namespace SportReserve.Worker.Emails;

public class SmtpEmailSender(IOptions<SmtpOptions> options) : IEmailSender
{
    private const string SenderName = "SportReserve";
    private const int ImplicitTlsPort = 465;
    private const int TimeoutMilliseconds = 10_000;

    public async Task SendAsync(
        string recipientEmail, string recipientName, EmailContent content, CancellationToken cancellationToken)
    {
        var smtp = options.Value;

        using var message = new MimeMessage();
        message.From.Add(new MailboxAddress(SenderName, smtp.From));
        message.To.Add(new MailboxAddress(recipientName, recipientEmail));
        message.Subject = content.Subject;
        message.Body = new TextPart("plain") { Text = content.Body };

        using var client = new SmtpClient { Timeout = TimeoutMilliseconds };
        await client.ConnectAsync(smtp.Host, smtp.Port, GetSecurity(smtp), cancellationToken);
        if (smtp.User.Length > 0)
        {
            await client.AuthenticateAsync(smtp.User, smtp.Password, cancellationToken);
        }

        // Bez DisconnectAsync: server je poruku već prihvatio, a greška pri odjavi bi izazvala ponovno slanje.
        await client.SendAsync(new SmtpSendRequest(message), cancellationToken);
    }

    // StartTls je obavezan, a ne "ako ga server nudi": inače bi lozinka mogla otići nešifrovana.
    private static SecureSocketOptions GetSecurity(SmtpOptions smtp)
    {
        if (!smtp.UseSsl)
        {
            return SecureSocketOptions.None;
        }

        return smtp.Port == ImplicitTlsPort ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls;
    }
}
