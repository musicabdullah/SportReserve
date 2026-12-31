using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Seed;

// Neaktivnom objektu i terenu je ModifiedAt vrijeme deaktivacije.
internal sealed class FacilitySeed
{
    private const int DeactivatedDaysAgo = 30;

    private readonly DateTime _nowUtc;
    private readonly ReferenceSeed _reference;

    public FacilitySeed(DateTime nowUtc, DateOnly today, ReferenceSeed reference)
    {
        _nowUtc = nowUtc;
        _reference = reference;
        Facilities = CreateFacilities();
        Courts = Facilities.SelectMany(facility => facility.Courts).ToList();
        Blocks = CreateBlocks(today);
    }

    public IReadOnlyList<SportsFacility> Facilities { get; }
    public IReadOnlyList<Court> Courts { get; }
    public IReadOnlyList<CourtBlock> Blocks { get; }

    public IEnumerable<BaseEntity> All =>
        [.. Facilities, .. Courts, .. Courts.SelectMany(court => court.Schedules), .. Blocks];

    public Court FindCourt(string facility, string court) =>
        Courts.Single(entity => entity.SportsFacility.Name == facility && entity.Name == court);

    private List<SportsFacility> CreateFacilities() =>
    [
        Facility("SC Neretva", "Mostar", "Bulevar narodne revolucije 12", "036 555 120",
            "Zatvoreni i otvoreni tereni sa svlačionicama i parkingom. Rekviziti dostupni na recepciji.",
            [("08:00", "23:00")],
            [
                Court("Teren A", "Mali fudbal", "Umjetna trava", "Otvoreni", 10, 60, 60),
                Court("Teren B", "Košarka", "Parket", "Zatvoreni", 10, 60, 50),
                Court("Teren C", "Tenis", "Šljaka", "Otvoreni", 4, 60, 30),
            ]),
        Facility("Arena Centar", "Sarajevo", "Zmaja od Bosne 44", "033 555 144",
            "Dvije dvorane s tribinama, svlačionicama i kafićem.",
            [("08:00", "23:00")],
            [
                Court("Dvorana 1", "Košarka", "Parket", "Zatvoreni", 10, 60, 70),
                Court("Dvorana 2", "Odbojka", "Parket", "Zatvoreni", 12, 60, 60),
            ]),
        Facility("Tenis klub Hum", "Mostar", "Kralja Tvrtka 5", "036 555 105",
            "Otvoreni i natkriveni tenis tereni s rasvjetom. Reketi se mogu iznajmiti.",
            [("08:00", "12:00"), ("15:00", "22:00")],
            [
                Court("Teren 1", "Tenis", "Šljaka", "Otvoreni", 4, 60, 25),
                Court("Teren 2", "Tenis", "Šljaka", "Otvoreni", 4, 60, 25),
                Court("Teren 3", "Tenis", "Tartan", "Natkriveni", 4, 60, 30),
                Court("Teren 4", "Tenis", "Beton", "Otvoreni", 4, 60, 20, isActive: false),
            ]),
        Facility("Padel Point", "Sarajevo", "Džemala Bijedića 160", "033 555 160",
            "Padel tereni sa staklenim zidovima. Reketi i loptice se mogu iznajmiti.",
            [("08:00", "23:00")],
            [
                Court("Teren 1", "Padel", "Umjetna trava", "Natkriveni", 4, 60, 40),
                Court("Teren 2", "Padel", "Umjetna trava", "Natkriveni", 4, 60, 40),
                Court("Teren 3", "Padel", "Umjetna trava", "Otvoreni", 4, 90, 55),
            ]),
        Facility("Dvorana Mejdan", "Tuzla", "Mejdan bb", "035 555 130",
            "Gradska dvorana za rekreativce i klubove.",
            [("09:00", "22:30")],
            [
                Court("Velika sala", "Košarka", "Parket", "Zatvoreni", 10, 60, 55),
                Court("Mala sala", "Odbojka", "Parket", "Zatvoreni", 12, 60, 45),
                Court("Sala za fudbal", "Mali fudbal", "Parket", "Zatvoreni", 10, 60, 50),
            ]),
        Facility("Fudbal park Zenica", "Zenica", "Bilmišće 22", "032 555 122",
            "Tereni za mali fudbal. Objekat je zatvoren zbog renoviranja.",
            [("10:00", "22:00")],
            [
                Court("Teren 1", "Mali fudbal", "Umjetna trava", "Otvoreni", 12, 60, 45),
                Court("Teren 2", "Mali fudbal", "Umjetna trava", "Otvoreni", 12, 60, 45),
            ],
            isActive: false),
        Facility("SC Miljacka", "Sarajevo", "Obala Kulina bana 30", "033 555 130",
            "Višenamjenski centar uz rijeku, s teretanom i svlačionicama.",
            [("07:00", "23:00")],
            [
                Court("Glavna dvorana", "Rukomet", "Guma", "Zatvoreni", 14, 60, 80),
                Court("Balon", "Mali fudbal", "Umjetna trava", "Natkriveni", 12, 90, 95),
                Court("Badminton sala", "Badminton", "Guma", "Zatvoreni", 4, 30, 12),
            ]),
        Facility("Sportska dvorana Bosna", "Zenica", "Aska Borića 9", "032 555 109",
            "Dvorana za ekipne sportove.",
            [("09:00", "22:00")],
            [
                Court("Dvorana A", "Košarka", "Parket", "Zatvoreni", 10, 60, 45),
                Court("Dvorana B", "Rukomet", "Parket", "Zatvoreni", 14, 90, 75),
            ],
            openOnSunday: false),
        Facility("Tenis centar Vrbas", "Banja Luka", "Aleja Svetog Save 18", "051 555 118",
            "Tenis i padel u parku uz Vrbas.",
            [("08:00", "22:00")],
            [
                Court("Teren 1", "Tenis", "Šljaka", "Otvoreni", 4, 60, 28),
                Court("Teren 2", "Tenis", "Beton", "Otvoreni", 4, 90, 35),
                Court("Padel teren", "Padel", "Umjetna trava", "Otvoreni", 4, 90, 50),
            ]),
        Facility("Arena Krajina", "Banja Luka", "Krajiških brigada 2", "051 555 102",
            "Teren za mali fudbal i dvorana za odbojku.",
            [("09:00", "23:00")],
            [
                Court("Teren 1", "Mali fudbal", "Umjetna trava", "Natkriveni", 12, 90, 80),
                Court("Dvorana", "Odbojka", "Parket", "Zatvoreni", 12, 60, 45),
            ]),
        Facility("SC Una", "Bihać", "Bihaćkih branilaca 7", "037 555 107",
            "Otvoreni tereni u blizini Une.",
            [("09:00", "21:00")],
            [
                Court("Teren 1", "Mali fudbal", "Umjetna trava", "Otvoreni", 10, 60, 40),
                Court("Ulični koš", "Košarka", "Beton", "Otvoreni", 6, 30, 10),
            ],
            openOnSunday: false),
        Facility("Padel klub Stari Grad", "Mostar", "Maršala Tita 60", "036 555 160",
            "Dva padel terena, jedan natkriven.",
            [("09:00", "23:00")],
            [
                Court("Teren 1", "Padel", "Umjetna trava", "Natkriveni", 4, 60, 36),
                Court("Teren 2", "Padel", "Umjetna trava", "Otvoreni", 4, 60, 32),
            ]),
        Facility("Sportski park Jezero", "Konjic", "Donje Polje bb", "036 555 170",
            "Otvoreni tereni s pogledom na jezero.",
            [("10:00", "21:00")],
            [
                Court("Teren 1", "Mali fudbal", "Tartan", "Otvoreni", 10, 60, 30),
                Court("Teren 2", "Odbojka", "Tartan", "Otvoreni", 12, 60, 25),
            ]),
        Facility("Badminton centar Ilidža", "Sarajevo", "Rustempašina 25", "033 555 125",
            "Tereni za badminton, pogodni i za početnike.",
            [("08:00", "22:00")],
            [
                Court("Teren 1", "Badminton", "Guma", "Zatvoreni", 4, 30, 10),
                Court("Teren 2", "Badminton", "Guma", "Zatvoreni", 4, 30, 10),
                Court("Teren 3", "Badminton", "Parket", "Zatvoreni", 4, 60, 18),
            ]),
    ];

    private SportsFacility Facility(
        string name, string city, string address, string phone, string description,
        (string From, string To)[] hours, Court[] courts, bool openOnSunday = true, bool isActive = true)
    {
        var facility = new SportsFacility
        {
            Name = name,
            City = _reference.Cities.Single(entity => entity.Name == city),
            Address = address,
            Phone = phone,
            Description = description,
            WorkingHours = string.Join(", ", hours.Select(interval => $"{interval.From} – {interval.To}"))
                + (openOnSunday ? string.Empty : ", nedjeljom zatvoreno"),
            IsActive = isActive,
            ModifiedAt = isActive ? null : _nowUtc.AddDays(-DeactivatedDaysAgo),
            Courts = courts,
        };

        var days = Enum.GetValues<DayOfWeek>().Where(day => openOnSunday || day != DayOfWeek.Sunday).ToList();
        foreach (var court in courts)
        {
            court.SportsFacility = facility;
            court.Schedules = days
                .SelectMany(day => hours.Select(interval => new CourtSchedule
                {
                    Court = court,
                    DayOfWeek = day,
                    StartTime = TimeOnly.ParseExact(interval.From, "HH:mm"),
                    EndTime = TimeOnly.ParseExact(interval.To, "HH:mm"),
                }))
                .ToList();
        }

        return facility;
    }

    private Court Court(
        string name, string sport, string surface, string type, int capacity, int minutes, decimal price, bool isActive = true) =>
        new()
        {
            Name = name,
            Sport = _reference.Sports.Single(entity => entity.Name == sport),
            SurfaceType = _reference.SurfaceTypes.Single(entity => entity.Name == surface),
            CourtType = _reference.CourtTypes.Single(entity => entity.Name == type),
            Capacity = capacity,
            SlotDurationMinutes = minutes,
            Price = price,
            IsActive = isActive,
            ModifiedAt = isActive ? null : _nowUtc.AddDays(-DeactivatedDaysAgo),
        };

    private List<CourtBlock> CreateBlocks(DateOnly today) =>
    [
        Block("SC Neretva", "Teren A", today.AddDays(-120), 8, 12, "Održavanje", "Zamjena mreža na golovima."),
        Block("Arena Centar", "Dvorana 1", today.AddDays(-95), 8, 23, "Turnir", "Gradski turnir u košarci."),
        Block("Padel Point", "Teren 2", today.AddDays(-70), 16, 20, "Privatni događaj"),
        Block("Dvorana Mejdan", "Velika sala", today.AddDays(-52), 9, 22, "Zatvoren objekat", "Državni praznik."),
        Block("Dvorana Mejdan", "Mala sala", today.AddDays(-52), 9, 22, "Zatvoren objekat", "Državni praznik."),
        Block("Dvorana Mejdan", "Sala za fudbal", today.AddDays(-52), 9, 22, "Zatvoren objekat", "Državni praznik."),
        Block("Tenis klub Hum", "Teren 1", today.AddDays(-30), 8, 12, "Održavanje", "Ravnanje podloge."),
        Block("SC Miljacka", "Balon", today.AddDays(-12), 7, 14, "Održavanje"),
        Block("SC Neretva", "Teren B", today.AddDays(1), 8, 12, "Održavanje", "Lakiranje parketa."),
        Block("Arena Centar", "Dvorana 2", today.AddDays(2), 16, 22, "Turnir", "Turnir srednjih škola u odbojci."),
        Block("Tenis klub Hum", "Teren 3", today.AddDays(4), 15, 18, "Privatni događaj"),
        Block("Padel Point", "Teren 1", today.AddDays(6), 8, 11, "Održavanje", "Čišćenje staklenih zidova."),
        Block("Arena Krajina", "Teren 1", today.AddDays(9), 9, 23, "Turnir", "Cjelodnevni turnir u malom fudbalu."),
        Block("Badminton centar Ilidža", "Teren 2", today.AddDays(12), 8, 22, "Održavanje", "Zamjena podloge."),
    ];

    private CourtBlock Block(
        string facility, string court, DateOnly date, int fromHour, int toHour, string reason, string? note = null)
    {
        // Prošle blokade su unesene sedmicu ranije, a buduće prije ovog trenutka.
        var weekBefore = date.AddDays(-7).ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc);
        var yesterday = _nowUtc.AddDays(-1);
        return new CourtBlock
        {
            Court = FindCourt(facility, court),
            Date = date,
            StartTime = new TimeOnly(fromHour, 0),
            EndTime = new TimeOnly(toHour, 0),
            BlockReason = _reference.BlockReasons.Single(entity => entity.Name == reason),
            Note = note,
            CreatedAt = weekBefore < yesterday ? weekBefore : yesterday,
        };
    }
}
