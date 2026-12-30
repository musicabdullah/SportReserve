using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Availability;

// Pravilo dostupnosti termina na jednom mjestu. Ne čita bazu ni sat, pa se testira bez baze.
public static class SlotCalculator
{
    public static IReadOnlyList<SlotTime> GetSlotTimes(
        DateOnly date, IEnumerable<CourtSchedule> schedules, int slotDurationMinutes, TimeZoneInfo timeZone)
    {
        var duration = TimeSpan.FromMinutes(slotDurationMinutes);
        var slots = new List<SlotTime>();

        foreach (var schedule in schedules.Where(schedule => schedule.DayOfWeek == date.DayOfWeek).OrderBy(schedule => schedule.StartTime))
        {
            // Termin koji ne stane do kraja intervala se ne nudi.
            for (var start = schedule.StartTime; schedule.EndTime - start >= duration; start = start.Add(duration))
            {
                var end = start.Add(duration);
                var localStart = date.ToDateTime(start);
                var localEnd = date.ToDateTime(end);

                // Pri prelasku na ljetno vrijeme sat 02:00–03:00 ne postoji, a pri prelasku na zimsko se ponavlja.
                // Termin se nudi samo ako oba kraja postoje i ako stvarno traje koliko i trajanje terena.
                if (timeZone.IsInvalidTime(localStart) || timeZone.IsInvalidTime(localEnd))
                {
                    continue;
                }

                var startUtc = TimeZoneInfo.ConvertTimeToUtc(localStart, timeZone);
                var endUtc = TimeZoneInfo.ConvertTimeToUtc(localEnd, timeZone);
                if (endUtc - startUtc == duration)
                {
                    slots.Add(new SlotTime(start, end, startUtc, endUtc));
                }
            }
        }

        return slots;
    }

    public static IReadOnlyList<SlotResponse> GetSlots(
        Court court,
        DateOnly date,
        IEnumerable<CourtBlock> blocks,
        IEnumerable<Reservation> reservations,
        TimeZoneInfo timeZone,
        DateTime nowUtc)
    {
        if (!court.IsActive || !court.SportsFacility.IsActive || !court.SportsFacility.City.IsActive)
        {
            return [];
        }

        var dayBlocks = blocks.Where(block => block.Date == date).ToList();

        // Aktivna rezervacija je ona koja zauzima termin (na čekanju ili potvrđena), isto kao u unique indeksu termina.
        var activeReservations = reservations.Where(reservation => reservation.HoldsSlot).ToList();

        return GetSlotTimes(date, court.Schedules, court.SlotDurationMinutes, timeZone)
            .Where(slot => slot.StartUtc > nowUtc)
            .Select(slot => new SlotResponse(
                slot.StartUtc,
                slot.EndUtc,
                GetStatus(slot, dayBlocks, activeReservations),
                court.Price))
            .ToList();
    }

    public static void ValidateDate(DateOnly date, DateTime nowUtc, TimeZoneInfo timeZone)
    {
        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(nowUtc, timeZone));

        if (date < today)
        {
            ThrowDateError("Datum ne može biti u prošlosti.");
        }

        if (date > today.AddDays(ReservationRules.MaxDaysAhead))
        {
            ThrowDateError($"Termini se mogu pregledati najviše {ReservationRules.MaxDaysAhead} dana unaprijed.");
        }
    }

    // Blokada ima prednost: preko aktivne rezervacije se ne može napraviti, pa oboje znači zastarjele podatke.
    private static SlotStatus GetStatus(SlotTime slot, List<CourtBlock> blocks, List<Reservation> reservations)
    {
        if (blocks.Any(block => block.StartTime < slot.End && slot.Start < block.EndTime))
        {
            return SlotStatus.Blocked;
        }

        return reservations.Any(reservation => reservation.StartUtc < slot.EndUtc && slot.StartUtc < reservation.EndUtc)
            ? SlotStatus.Booked
            : SlotStatus.Free;
    }

    private static void ThrowDateError(string message) =>
        throw new ValidationException(ValidationException.DefaultMessage, new Dictionary<string, string[]> { ["date"] = [message] });
}
