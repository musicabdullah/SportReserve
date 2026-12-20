using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Enums;
using SportReserve.Model.Messages;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Worker.Emails;

namespace SportReserve.Worker.Consumers;

// Obrada jedne poruke, odvojena od RabbitMQ kanala da se može testirati bez brokera.
public class EmailMessageHandler(
    IServiceScopeFactory scopeFactory,
    IEmailSender emailSender,
    TimeProvider timeProvider,
    ILogger<EmailMessageHandler> logger)
{
    private const int MaxErrorLength = 1000;

    // Prvi pokušaj ide odmah, a poslije svakog neuspjeha se čeka duplo duže.
    private static readonly TimeSpan[] RetryDelays =
        [TimeSpan.FromSeconds(1), TimeSpan.FromSeconds(2), TimeSpan.FromSeconds(4), TimeSpan.FromSeconds(8)];

    // True: poruka je obrađena. False: poruka se ne može obraditi i ide u email.dlq.
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, CancellationToken cancellationToken)
    {
        var message = Deserialize(body);
        if (message is null)
        {
            return false;
        }

        await using var scope = scopeFactory.CreateAsyncScope();
        var context = scope.ServiceProvider.GetRequiredService<SportReserveDbContext>();
        var contentBuilder = scope.ServiceProvider.GetRequiredService<EmailContentBuilder>();

        var preparation = await PrepareWithRetryAsync(context, contentBuilder, message, cancellationToken);
        return preparation.Email is null
            ? preparation.IsHandled
            : await SendWithRetryAsync(context, preparation.Email, cancellationToken);
    }

    // Kratak prekid baze ne smije isprazniti red u email.dlq. Priprema se smije ponoviti, jer email još nije poslan.
    private async Task<Preparation> PrepareWithRetryAsync(
        SportReserveDbContext context,
        EmailContentBuilder contentBuilder,
        EmailRequested message,
        CancellationToken cancellationToken)
    {
        for (var attempt = 0; ; attempt++)
        {
            try
            {
                return await PrepareAsync(context, contentBuilder, message, cancellationToken);
            }
            catch (Exception exception) when (attempt < RetryDelays.Length && !cancellationToken.IsCancellationRequested)
            {
                logger.LogWarning(exception, "Priprema emaila nije uspjela (poruka {MessageId}).", message.MessageId);
            }

            await Task.Delay(RetryDelays[attempt], timeProvider, cancellationToken);
        }
    }

    private async Task<Preparation> PrepareAsync(
        SportReserveDbContext context,
        EmailContentBuilder contentBuilder,
        EmailRequested message,
        CancellationToken cancellationToken)
    {
        // Zapis iz prethodnog, neuspjelog pokušaja bi se inače upisao dvaput.
        context.ChangeTracker.Clear();

        var notification = await context.EmailNotifications
            .SingleOrDefaultAsync(entity => entity.MessageId == message.MessageId, cancellationToken);
        if (notification?.Status == EmailStatus.Sent)
        {
            logger.LogInformation("Poruka {MessageId} je već obrađena, email se ne šalje ponovo.", message.MessageId);
            return new Preparation(IsHandled: true, Email: null);
        }

        var user = await context.Users
            .Where(entity => entity.Id == message.UserId)
            .Select(entity => new { entity.FirstName, entity.LastName, entity.Email })
            .SingleOrDefaultAsync(cancellationToken);
        var content = user is null ? null : await contentBuilder.BuildAsync(message, user.FirstName, cancellationToken);
        if (user is null || content is null)
        {
            logger.LogError(
                "Poruka {MessageId} ({EmailType}) nema sve podatke: korisnik {UserId}, rezervacija {ReservationId}.",
                message.MessageId, message.Type, message.UserId, message.ReservationId);
            return new Preparation(IsHandled: false, Email: null);
        }

        if (notification is null)
        {
            notification = new EmailNotification
            {
                MessageId = message.MessageId,
                Type = message.Type,
                UserId = message.UserId,
                ReservationId = message.ReservationId,
            };
            context.EmailNotifications.Add(notification);
        }

        notification.Status = EmailStatus.Pending;
        notification.RecipientEmail = user.Email;
        await context.SaveChangesAsync(cancellationToken);

        return new Preparation(
            IsHandled: false, new PreparedEmail(notification, $"{user.FirstName} {user.LastName}", content));
    }

    private async Task<bool> SendWithRetryAsync(
        SportReserveDbContext context, PreparedEmail email, CancellationToken cancellationToken)
    {
        var notification = email.Notification;
        for (var attempt = 0; ; attempt++)
        {
            var error = await TrySendAsync(email, cancellationToken);
            var isLastAttempt = attempt == RetryDelays.Length;

            notification.Attempts++;
            notification.Error = error;
            if (error is null)
            {
                notification.Status = EmailStatus.Sent;
                notification.SentAt = DateTime.UtcNow;

                // Prije upisa u bazu: ako upis ne uspije, iz loga se i dalje vidi da je email otišao.
                logger.LogInformation("Email {EmailType} za korisnika {UserId} je poslan (poruka {MessageId}).",
                    notification.Type, notification.UserId, notification.MessageId);
            }
            else if (isLastAttempt)
            {
                notification.Status = EmailStatus.Failed;
            }

            // Bez tokena: ishod slanja se mora upisati i kad se Worker gasi, inače bi se email poslao ponovo.
            await context.SaveChangesAsync(CancellationToken.None);

            if (error is null)
            {
                return true;
            }

            if (isLastAttempt)
            {
                logger.LogError("Email nije poslan ni poslije {Attempts} pokušaja, poruka {MessageId} ide u {Queue}.",
                    attempt + 1, notification.MessageId, QueueNames.EmailDeadLetter);
                return false;
            }

            await Task.Delay(RetryDelays[attempt], timeProvider, cancellationToken);
        }
    }

    // Hvata se samo greška slanja. Upis u bazu je van ovog bloka, da njegova greška ne ponovi već poslan email.
    private async Task<string?> TrySendAsync(PreparedEmail email, CancellationToken cancellationToken)
    {
        try
        {
            // WaitAsync: DNS upit za nedostupan SMTP server se ne može otkazati, pa bi gašenje Workera čekalo na njega.
            await emailSender
                .SendAsync(email.Notification.RecipientEmail, email.RecipientName, email.Content, cancellationToken)
                .WaitAsync(cancellationToken);
            return null;
        }
        catch (Exception exception) when (!cancellationToken.IsCancellationRequested)
        {
            logger.LogWarning(exception, "Slanje emaila nije uspjelo (poruka {MessageId}).", email.Notification.MessageId);
            return exception.Message.Length > MaxErrorLength ? exception.Message[..MaxErrorLength] : exception.Message;
        }
    }

    private EmailRequested? Deserialize(ReadOnlyMemory<byte> body)
    {
        try
        {
            var message = JsonSerializer.Deserialize<EmailRequested>(body.Span);
            if (message is not null && message.MessageId != Guid.Empty && Enum.IsDefined(message.Type))
            {
                return message;
            }

            logger.LogError("Poruka {MessageId} nije ispravna: nedostaje ID ili tip nije poznat.", message?.MessageId);
        }
        catch (JsonException exception)
        {
            logger.LogError(exception, "Poruka nije ispravan JSON zahtjev za email.");
        }

        return null;
    }

    private sealed record PreparedEmail(EmailNotification Notification, string RecipientName, EmailContent Content);

    // Bez emaila je obrada završena: IsHandled kaže je li poruka već ranije obrađena ili nije ispravna.
    private sealed record Preparation(bool IsHandled, PreparedEmail? Email);
}
