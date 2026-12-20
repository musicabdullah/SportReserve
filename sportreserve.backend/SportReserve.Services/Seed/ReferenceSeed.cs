using SportReserve.Model.Constants;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Seed;

internal sealed class ReferenceSeed
{
    public Role AdminRole { get; } = new() { Name = AppRoles.Admin, IsSystem = true };
    public Role UserRole { get; } = new() { Name = AppRoles.User, IsSystem = true };

    public ReservationStatus Pending { get; } = new()
    {
        Name = "Na čekanju",
        Code = ReservationStatusCodes.Pending,
        Description = "Termin je zadržan dok korisnik ne potvrdi rezervaciju.",
        Color = "#C2410C",
        IsSystem = true,
    };

    public ReservationStatus Confirmed { get; } = new()
    {
        Name = "Potvrđena",
        Code = ReservationStatusCodes.Confirmed,
        Description = "Korisnik je potvrdio rezervaciju.",
        Color = "#15803D",
        CountsTowardsValue = true,
        IsSystem = true,
    };

    public ReservationStatus Completed { get; } = new()
    {
        Name = "Završena",
        Code = ReservationStatusCodes.Completed,
        Description = "Termin je prošao.",
        Color = "#475569",
        CountsTowardsValue = true,
        IsSystem = true,
    };

    public ReservationStatus Cancelled { get; } = new()
    {
        Name = "Otkazana",
        Code = ReservationStatusCodes.Cancelled,
        Description = "Rezervacija je otkazana ili nije potvrđena na vrijeme.",
        Color = "#B91C1C",
        IsSystem = true,
    };

    public ReservationStatus NoShow { get; } = new()
    {
        Name = "Nije se pojavio",
        Description = "Termin je prošao, a korisnik nije došao.",
        Color = "#1D4ED8",
    };

    public CourtType Outdoor { get; } = new() { Name = "Otvoreni" };

    public CancellationReason CourtFailure { get; } = new() { Name = "Kvar na terenu" };
    public CancellationReason BadWeather { get; } = new() { Name = "Loši vremenski uslovi" };
    public CancellationReason InactiveCancellationReason { get; } = new() { Name = "Greška pri unosu", IsActive = false };

    public IReadOnlyList<City> Cities { get; } =
    [
        new() { Name = "Mostar", PostalCode = "88000" },
        new() { Name = "Sarajevo", PostalCode = "71000" },
        new() { Name = "Tuzla", PostalCode = "75000" },
        new() { Name = "Zenica", PostalCode = "72000" },
        new() { Name = "Banja Luka", PostalCode = "78000" },
        new() { Name = "Bihać", PostalCode = "77000" },
        new() { Name = "Konjic", PostalCode = "88400" },
        new() { Name = "Trebinje", PostalCode = "89101", IsActive = false },
    ];

    public IReadOnlyList<Sport> Sports { get; } =
    [
        new() { Name = "Mali fudbal", Description = "Fudbal na manjem terenu, najčešće 5 na 5." },
        new() { Name = "Košarka", Description = "Dvoranska i ulična košarka." },
        new() { Name = "Tenis", Description = "Pojedinačna igra i parovi." },
        new() { Name = "Padel", Description = "Igra u parovima na ograđenom terenu." },
        new() { Name = "Odbojka", Description = "Dvoranska i rekreativna odbojka." },
        new() { Name = "Rukomet", Description = "Dvoranski rukomet." },
        new() { Name = "Badminton", Description = "Pojedinačna igra i parovi u dvorani." },
    ];

    public IReadOnlyList<SurfaceType> SurfaceTypes { get; } =
    [
        new() { Name = "Umjetna trava" },
        new() { Name = "Parket" },
        new() { Name = "Šljaka" },
        new() { Name = "Tartan" },
        new() { Name = "Beton" },
        new() { Name = "Guma" },
    ];

    public IReadOnlyList<CourtType> OtherCourtTypes { get; } =
    [
        new() { Name = "Zatvoreni" },
        new() { Name = "Natkriveni" },
    ];

    public IReadOnlyList<CourtType> CourtTypes => [Outdoor, .. OtherCourtTypes];

    public IReadOnlyList<CancellationReason> UserCancellationReasons { get; } =
    [
        new() { Name = "Spriječenost igrača" },
        new() { Name = "Promjena plana" },
    ];

    public IReadOnlyList<BlockReason> BlockReasons { get; } =
    [
        new() { Name = "Održavanje" },
        new() { Name = "Turnir" },
        new() { Name = "Zatvoren objekat" },
        new() { Name = "Privatni događaj" },
    ];

    public IEnumerable<BaseEntity> All =>
    [
        AdminRole, UserRole,
        Pending, Confirmed, Completed, Cancelled, NoShow,
        .. Cities, .. Sports, .. SurfaceTypes, .. CourtTypes,
        .. UserCancellationReasons, CourtFailure, BadWeather, InactiveCancellationReason,
        .. BlockReasons,
    ];
}
