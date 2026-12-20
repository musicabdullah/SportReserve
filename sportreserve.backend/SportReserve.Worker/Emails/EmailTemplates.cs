using System.Globalization;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;

namespace SportReserve.Worker.Emails;

public record ReservationDetails(
    string Number, string FacilityName, string FacilityAddress, string CourtName, DateTime StartUtc, DateTime EndUtc, decimal Price);

public record CancellationDetails(StatusChangeActor Actor, string? Reason);

// Emailovi su običan tekst, pa ime ili razlog otkazivanja ne mogu ubaciti HTML.
public static class EmailTemplates
{
    private static readonly NumberFormatInfo PriceFormat = new() { NumberDecimalSeparator = "," };

    public static EmailContent PasswordReset(string firstName, string code) => Create(
        "Kod za reset lozinke",
        firstName,
        $"Vaš kod za reset lozinke je {code}. Kod važi {PasswordResetRules.CodeValidMinutes} minuta.",
        "Ako niste tražili reset lozinke, zanemarite ovu poruku.");

    public static EmailContent ReservationConfirmed(string firstName, ReservationDetails reservation, TimeZoneInfo timeZone) => Create(
        $"Rezervacija {reservation.Number} je potvrđena",
        firstName,
        $"Vaša rezervacija {reservation.Number} je potvrđena.",
        $"""
        Objekat: {reservation.FacilityName}, {reservation.FacilityAddress}
        Teren: {reservation.CourtName}
        Termin: {FormatSlot(reservation, timeZone)}
        Cijena: {reservation.Price.ToString("0.00", PriceFormat)} KM
        """,
        $"Rezervaciju možete otkazati najkasnije {ReservationRules.CancellationDeadlineHours} sata prije početka termina.");

    public static EmailContent ReservationCancelled(
        string firstName, ReservationDetails reservation, CancellationDetails cancellation, TimeZoneInfo timeZone)
    {
        var details = $"""
            Rezervacija: {reservation.Number}
            Objekat: {reservation.FacilityName}, {reservation.FacilityAddress}
            Teren: {reservation.CourtName}
            Termin: {FormatSlot(reservation, timeZone)}
            """;
        if (!string.IsNullOrWhiteSpace(cancellation.Reason))
        {
            details += $"{Environment.NewLine}Razlog: {cancellation.Reason}";
        }

        return Create(
            $"Rezervacija {reservation.Number} je otkazana", firstName, DescribeCancellation(cancellation.Actor), details);
    }

    public static EmailContent AccountDeactivated(string firstName) => Create(
        "Vaš račun je deaktiviran",
        firstName,
        "Administrator je deaktivirao vaš račun. Predstojeće rezervacije su otkazane.");

    private static string DescribeCancellation(StatusChangeActor actor) => actor switch
    {
        StatusChangeActor.User => "Otkazali ste rezervaciju.",
        StatusChangeActor.Admin => "Administrator je otkazao vašu rezervaciju.",
        _ => "Rezervacija je automatski otkazana.",
    };

    private static string FormatSlot(ReservationDetails reservation, TimeZoneInfo timeZone)
    {
        var start = TimeZoneInfo.ConvertTimeFromUtc(reservation.StartUtc, timeZone);
        var end = TimeZoneInfo.ConvertTimeFromUtc(reservation.EndUtc, timeZone);
        return string.Create(CultureInfo.InvariantCulture, $"{start:dd.MM.yyyy. HH:mm}–{end:HH:mm}");
    }

    private static EmailContent Create(string subject, string firstName, params string[] paragraphs) => new(
        subject,
        string.Join(Environment.NewLine + Environment.NewLine, [$"Pozdrav {firstName},", .. paragraphs, "SportReserve"]));
}
