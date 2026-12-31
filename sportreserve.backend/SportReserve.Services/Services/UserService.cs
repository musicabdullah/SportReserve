using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Configuration;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Services.Security;

namespace SportReserve.Services.Services;

public class UserService(
    SportReserveDbContext context,
    ICurrentUserService currentUser,
    IOptions<ReservationOptions> options,
    ILogger<UserService> logger) : IUserService
{
    private readonly TimeZoneInfo _timeZone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    public async Task<UserProfileResponse> GetProfileAsync(CancellationToken cancellationToken) =>
        await context.Users
            .Where(user => user.Id == currentUser.UserId)
            .SelectProfile(context)
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Korisnik ne postoji.");

    // Izmjene idu kroz ExecuteUpdate, da se uz korisnika ne učitava i njegova slika. Zato se ModifiedAt postavlja ručno.
    public async Task<UserProfileResponse> UpdateProfileAsync(ProfileUpdateRequest request, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        await ThrowIfNewCityInactiveAsync(userId, request.CityId, cancellationToken);

        var firstName = request.FirstName.Trim();
        var lastName = request.LastName.Trim();
        var now = DateTime.UtcNow;
        await context.Users
            .Where(user => user.Id == userId)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(user => user.FirstName, firstName)
                .SetProperty(user => user.LastName, lastName)
                .SetProperty(user => user.Phone, request.Phone)
                .SetProperty(user => user.CityId, request.CityId)
                .SetProperty(user => user.ModifiedAt, now), cancellationToken);

        logger.LogInformation("Korisnik {UserId} je izmijenio profil.", userId);
        return await GetProfileAsync(cancellationToken);
    }

    public async Task ChangePasswordAsync(ChangePasswordRequest request, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var current = await context.Users
            .Where(user => user.Id == userId)
            .Select(user => new { user.PasswordHash, user.PasswordSalt })
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException("Korisnik ne postoji.");

        if (!PasswordHasher.Verify(request.CurrentPassword, current.PasswordHash, current.PasswordSalt))
        {
            throw WrongCurrentPassword();
        }

        var (hash, salt) = PasswordHasher.Hash(request.NewPassword);
        var now = DateTime.UtcNow;

        // Uslov na stari hash: ako je lozinka u međuvremenu promijenjena (npr. reset kodom), ova izmjena je ne prepisuje.
        var updatedRows = await context.Users
            .Where(user => user.Id == userId && user.PasswordHash == current.PasswordHash)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(user => user.PasswordHash, hash)
                .SetProperty(user => user.PasswordSalt, salt)
                .SetProperty(user => user.ModifiedAt, now), cancellationToken);
        if (updatedRows == 0)
        {
            throw WrongCurrentPassword();
        }

        logger.LogInformation("Korisnik {UserId} je promijenio lozinku.", userId);
    }

    public async Task UpdateImageAsync(Stream image, string? contentType, CancellationToken cancellationToken)
    {
        if (image.Length > ProfileImageRules.MaxSizeBytes)
        {
            throw FieldError("image", ProfileImageRules.SizeMessage);
        }

        using var buffer = new MemoryStream();
        await image.CopyToAsync(buffer, cancellationToken);
        var content = buffer.ToArray();

        var detectedType = ImageSignatures.DetectContentType(content);
        if (detectedType is null || !string.Equals(detectedType, contentType, StringComparison.OrdinalIgnoreCase))
        {
            throw FieldError("image", ProfileImageRules.FormatMessage);
        }

        var userId = currentUser.UserId;
        var now = DateTime.UtcNow;
        await context.Users
            .Where(user => user.Id == userId)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(user => user.ProfileImage, content)
                .SetProperty(user => user.ProfileImageContentType, detectedType)
                .SetProperty(user => user.ModifiedAt, now), cancellationToken);

        logger.LogInformation("Korisnik {UserId} je promijenio sliku profila.", userId);
    }

    public Task<ProfileImageResponse> GetMyImageAsync(CancellationToken cancellationToken) =>
        GetImageAsync(currentUser.UserId, cancellationToken);

    public async Task<ProfileImageResponse> GetImageAsync(int userId, CancellationToken cancellationToken) =>
        await context.Users
            .Where(user => user.Id == userId && user.ProfileImage != null)
            .Select(user => new ProfileImageResponse(user.ProfileImage!, user.ProfileImageContentType!))
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Korisnik nema sliku profila.");

    // Događaji iz historije statusa potvrđenih rezervacija: potvrda je "Rezervacija kreirana", uz otkazivanje i
    // završen termin. Početni zapis na čekanju i dodatni statusi se ne prikazuju.
    public async Task<UserActivityResponse> GetActivityAsync(UserActivitySearchObject search, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var history = context.ReservationStatusHistory
            .AsNoTracking()
            .Where(entry => entry.Reservation.UserId == userId
                && entry.Reservation.ConfirmedAt != null
                && (entry.NewStatus.Code == ReservationStatusCodes.Confirmed
                    || entry.NewStatus.Code == ReservationStatusCodes.Cancelled
                    || entry.NewStatus.Code == ReservationStatusCodes.Completed));

        if (search.DateFrom.HasValue)
        {
            var fromUtc = LocalDates.StartOfDayUtc(search.DateFrom.Value, _timeZone);
            history = history.Where(entry => entry.CreatedAt >= fromUtc);
        }

        if (search.DateTo.HasValue)
        {
            var toUtc = LocalDates.StartOfDayUtc(search.DateTo.Value.AddDays(1), _timeZone);
            history = history.Where(entry => entry.CreatedAt < toUtc);
        }

        var activities = await history
            .OrderByDescending(entry => entry.CreatedAt)
            .ThenByDescending(entry => entry.Id)
            .Select(entry => new UserActivityItemResponse(
                entry.CreatedAt,
                entry.NewStatus.Code == ReservationStatusCodes.Confirmed ? UserActivityType.Created
                    : entry.NewStatus.Code == ReservationStatusCodes.Cancelled ? UserActivityType.Cancelled
                    : UserActivityType.Completed,
                entry.ReservationId,
                entry.Reservation.ReservationNumber,
                entry.Reservation.Court.SportsFacility.Name,
                entry.Reservation.Court.Name,
                entry.Reservation.Court.Sport.Name,
                entry.Reservation.StartUtc,
                entry.CancellationReason != null ? entry.CancellationReason.Name : entry.Note))
            .ToPagedResultAsync(search, cancellationToken);

        var counts = await history
            .GroupBy(entry => entry.NewStatus.Code)
            .Select(group => new { Code = group.Key, Count = group.Count() })
            .ToListAsync(cancellationToken);

        // Najčešći sport među rezervacijama kreiranim u periodu; pri istom broju prvi po nazivu.
        var topSport = await history
            .Where(entry => entry.NewStatus.Code == ReservationStatusCodes.Confirmed)
            .GroupBy(entry => entry.Reservation.Court.Sport.Name)
            .OrderByDescending(group => group.Count())
            .ThenBy(group => group.Key)
            .Select(group => group.Key)
            .FirstOrDefaultAsync(cancellationToken);

        return new UserActivityResponse(
            activities,
            new UserActivitySummaryResponse(
                counts.FirstOrDefault(count => count.Code == ReservationStatusCodes.Completed)?.Count ?? 0,
                counts.FirstOrDefault(count => count.Code == ReservationStatusCodes.Cancelled)?.Count ?? 0,
                topSport));
    }

    // Grad se provjerava samo kad se mijenja, da korisnik s kasnije deaktiviranim gradom može urediti ostale podatke.
    private async Task ThrowIfNewCityInactiveAsync(int userId, int? cityId, CancellationToken cancellationToken)
    {
        if (cityId is null || await context.Users.AnyAsync(user => user.Id == userId && user.CityId == cityId, cancellationToken))
        {
            return;
        }

        if (!await ReferenceChecks.IsActiveAsync<City>(context, cityId.Value, cancellationToken))
        {
            throw FieldError("cityId", "Izabrani grad ne postoji ili nije aktivan.");
        }
    }

    // Greška polja (400), a ne 401: aplikacija bi na 401 odjavila korisnika.
    private static ValidationException WrongCurrentPassword() => FieldError("currentPassword", "Trenutna lozinka nije ispravna.");

    private static ValidationException FieldError(string field, string message) =>
        new(ValidationException.DefaultMessage, new Dictionary<string, string[]> { [field] = [message] });
}
