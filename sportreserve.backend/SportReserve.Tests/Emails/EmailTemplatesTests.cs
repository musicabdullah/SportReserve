using SportReserve.Model.Enums;
using SportReserve.Worker.Emails;

namespace SportReserve.Tests.Emails;

public class EmailTemplatesTests
{
    private static readonly TimeZoneInfo TimeZone = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    [Fact]
    public void PasswordReset_ContainsCodeAndValidity()
    {
        var email = EmailTemplates.PasswordReset("Amar", "012345");

        Assert.Equal("Kod za reset lozinke", email.Subject);
        Assert.StartsWith("Pozdrav Amar,", email.Body);
        Assert.Contains("je 012345. Kod važi 15 minuta.", email.Body);
    }

    [Theory]
    [InlineData(1, "15.01.2027. 19:00–20:00")]
    [InlineData(7, "15.07.2027. 20:00–21:00")]
    public void ReservationConfirmed_ShowsLocalTimeAndPrice(int month, string expectedSlot)
    {
        var email = EmailTemplates.ReservationConfirmed("Amar", Reservation(month), TimeZone);

        Assert.Equal("Rezervacija R-2027-00001 je potvrđena", email.Subject);
        Assert.Contains("Objekat: Arena, Zmaja od Bosne 1", email.Body);
        Assert.Contains("Teren: Teren 1", email.Body);
        Assert.Contains($"Termin: {expectedSlot}", email.Body);
        Assert.Contains("Cijena: 25,50 KM", email.Body);
    }

    [Theory]
    [InlineData(StatusChangeActor.User, "Otkazali ste rezervaciju.")]
    [InlineData(StatusChangeActor.Admin, "Administrator je otkazao vašu rezervaciju.")]
    [InlineData(StatusChangeActor.System, "Rezervacija je automatski otkazana.")]
    public void ReservationCancelled_SaysWhoCancelledAndWhy(StatusChangeActor actor, string expected)
    {
        var email = EmailTemplates.ReservationCancelled(
            "Amar", Reservation(1), new CancellationDetails(actor, "Kvar rasvjete"), TimeZone);

        Assert.Equal("Rezervacija R-2027-00001 je otkazana", email.Subject);
        Assert.Contains(expected, email.Body);
        Assert.Contains("Razlog: Kvar rasvjete", email.Body);
    }

    [Theory]
    [InlineData(null)]
    [InlineData(" ")]
    public void ReservationCancelled_WithoutReason_OmitsReasonLine(string? reason)
    {
        var email = EmailTemplates.ReservationCancelled(
            "Amar", Reservation(1), new CancellationDetails(StatusChangeActor.User, reason), TimeZone);

        Assert.DoesNotContain("Razlog", email.Body);
    }

    [Fact]
    public void AccountDeactivated_MentionsCancelledReservations()
    {
        var email = EmailTemplates.AccountDeactivated("Amar");

        Assert.Equal("Vaš račun je deaktiviran", email.Subject);
        Assert.Contains("Predstojeće rezervacije su otkazane.", email.Body);
    }

    private static ReservationDetails Reservation(int month) => new(
        "R-2027-00001",
        "Arena",
        "Zmaja od Bosne 1",
        "Teren 1",
        new DateTime(2027, month, 15, 18, 0, 0, DateTimeKind.Utc),
        new DateTime(2027, month, 15, 19, 0, 0, DateTimeKind.Utc),
        25.5m);
}
