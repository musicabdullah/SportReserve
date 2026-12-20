using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Messages;
using SportReserve.Model.Requests;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Messaging;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

public class PasswordResetService(
    SportReserveDbContext context,
    IMessagePublisher publisher,
    ILogger<PasswordResetService> logger) : IPasswordResetService
{
    // Kad koda nema, provjerava se ovaj, da vrijeme odgovora ne otkriva da račun ne postoji.
    private static readonly (string Hash, string Salt) UnknownCode = PasswordHasher.Hash(Guid.NewGuid().ToString());

    public async Task ForgotPasswordAsync(ForgotPasswordRequest request, CancellationToken cancellationToken)
    {
        // Hashiranje je sporo, pa se radi i za nepostojeći račun: inače bi ga odao brži odgovor.
        var code = ResetCodeGenerator.Create();
        var (hash, salt) = PasswordHasher.Hash(code);

        var userId = await context.Users
            .Where(user => user.Email == request.Email && user.IsActive)
            .Select(user => (int?)user.Id)
            .FirstOrDefaultAsync(cancellationToken);
        if (userId is null)
        {
            logger.LogInformation("Reset lozinke zatražen za nepoznat ili neaktivan račun.");
            return;
        }

        // Istovremeni zahtjevi za isti račun čekaju jedan drugog, pa drugi vidi kod koji je prvi upisao.
        await using var transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        await LockUserAsync(userId.Value, cancellationToken);

        // Gledaju se i potrošeni kodovi: inače bi se poslije 5 pogrešnih pokušaja odmah dobilo novih 5.
        var now = DateTime.UtcNow;
        var newCodeAllowedAfter = now.AddSeconds(-PasswordResetRules.NewCodeDelaySeconds);
        if (await context.PasswordResetCodes.AnyAsync(
            entity => entity.UserId == userId && entity.CreatedAt > newCodeAllowedAfter, cancellationToken))
        {
            logger.LogInformation("Novi kod za reset nije poslan korisniku {UserId}, prethodni je tek zatražen.", userId);
            return;
        }

        var previousCodes = await context.PasswordResetCodes
            .Where(entity => entity.UserId == userId && entity.InvalidatedAt == null)
            .ToListAsync(cancellationToken);
        foreach (var previousCode in previousCodes)
        {
            previousCode.InvalidatedAt = now;
        }

        context.PasswordResetCodes.Add(new PasswordResetCode
        {
            UserId = userId.Value,
            CodeHash = hash,
            CodeSalt = salt,
            ExpiresUtc = now.AddMinutes(PasswordResetRules.CodeValidMinutes),
        });
        await context.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(CancellationToken.None);

        logger.LogInformation("Napravljen kod za reset lozinke korisnika {UserId}.", userId);
        await publisher.PublishAsync(new EmailRequested
        {
            MessageId = Guid.NewGuid(),
            Type = EmailType.PasswordReset,
            UserId = userId.Value,
            ResetCode = code,
        });
    }

    public async Task ResetPasswordAsync(ResetPasswordRequest request, CancellationToken cancellationToken)
    {
        // Važi samo najnoviji kod, i kad su dva istovremena zahtjeva napravila dva.
        var resetCode = await context.PasswordResetCodes
            .Where(entity => entity.User.Email == request.Email && entity.User.IsActive)
            .OrderByDescending(entity => entity.Id)
            .Select(entity => new { entity.Id, entity.UserId, entity.CodeHash, entity.CodeSalt })
            .FirstOrDefaultAsync(cancellationToken);

        var (codeHash, codeSalt) = resetCode is null ? UnknownCode : (resetCode.CodeHash, resetCode.CodeSalt);
        var isCodeCorrect = PasswordHasher.Verify(request.Code, codeHash, codeSalt);
        if (resetCode is null)
        {
            throw InvalidCode();
        }

        // Dalje bez tokena zahtjeva: prekid veze ne smije poništiti potrošen pokušaj.
        if (!isCodeCorrect)
        {
            await CountFailedAttemptAsync(resetCode.Id);
            logger.LogInformation("Pogrešan kod za reset lozinke korisnika {UserId}.", resetCode.UserId);
            throw InvalidCode();
        }

        var (passwordHash, passwordSalt) = PasswordHasher.Hash(request.NewPassword);

        // Bez commita se poništavaju obje izmjene. Korisnik se mijenja prije koda, istim redom kao kod zahtjeva za
        // novi kod, da dvije transakcije ne čekaju jedna drugu (deadlock).
        await using var transaction = await context.Database.BeginTransactionAsync(CancellationToken.None);
        if (!await TryChangePasswordAsync(resetCode.UserId, passwordHash, passwordSalt)
            || !await TryUseCodeAsync(resetCode.Id))
        {
            logger.LogInformation("Odbijen istekao ili potrošen kod za reset lozinke korisnika {UserId}.", resetCode.UserId);
            throw InvalidCode();
        }

        await transaction.CommitAsync(CancellationToken.None);
        logger.LogInformation("Korisnik {UserId} je resetovao lozinku.", resetCode.UserId);
    }

    // UPDATE koji ništa ne mijenja, ali SQL Server zaključa red korisnika do kraja transakcije.
    private Task<int> LockUserAsync(int userId, CancellationToken cancellationToken) =>
        context.Users
            .Where(user => user.Id == userId)
            .ExecuteUpdateAsync(setters => setters.SetProperty(user => user.IsActive, user => user.IsActive), cancellationToken);

    // Uslov i izmjena su jedna SQL naredba, pa istovremeni zahtjevi ne mogu dobiti više pokušaja od dozvoljenih.
    // ExecuteUpdate ne prolazi kroz AuditInterceptor, zato se ModifiedAt ovdje postavlja ručno.
    private Task<int> CountFailedAttemptAsync(int codeId)
    {
        var now = DateTime.UtcNow;
        return context.PasswordResetCodes
            .Where(code => code.Id == codeId && code.FailedAttempts < PasswordResetRules.MaxFailedAttempts)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(code => code.FailedAttempts, code => code.FailedAttempts + 1)
                .SetProperty(code => code.ModifiedAt, now), CancellationToken.None);
    }

    private async Task<bool> TryUseCodeAsync(int codeId)
    {
        var now = DateTime.UtcNow;
        var updatedRows = await context.PasswordResetCodes
            .Where(code => code.Id == codeId
                && code.InvalidatedAt == null
                && code.ExpiresUtc > now
                && code.FailedAttempts < PasswordResetRules.MaxFailedAttempts)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(code => code.InvalidatedAt, now)
                .SetProperty(code => code.ModifiedAt, now), CancellationToken.None);
        return updatedRows == 1;
    }

    private async Task<bool> TryChangePasswordAsync(int userId, string hash, string salt)
    {
        var now = DateTime.UtcNow;
        var updatedRows = await context.Users
            .Where(user => user.Id == userId && user.IsActive)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(user => user.PasswordHash, hash)
                .SetProperty(user => user.PasswordSalt, salt)
                .SetProperty(user => user.ModifiedAt, now), CancellationToken.None);
        return updatedRows == 1;
    }

    // Ista poruka za svaki razlog, da se ne otkrije postoji li račun ni da li je kod bio tačan.
    private static BusinessException InvalidCode() => new("Kod nije ispravan ili je istekao. Zatražite novi kod.");
}
