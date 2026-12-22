using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

// Zajednička pravila za "od–do" u rasporedu i blokadi. Termini se nižu po minutama, pa sekunde nemaju smisla.
internal static class TimeRangeRules
{
    public static IEnumerable<ValidationResult> Validate(TimeOnly? startTime, TimeOnly? endTime)
    {
        if (startTime is { } start && (start.Second != 0 || start.Millisecond != 0))
        {
            yield return new ValidationResult("Vrijeme se unosi u satima i minutama.", ["StartTime"]);
        }

        if (endTime is { } end && (end.Second != 0 || end.Millisecond != 0))
        {
            yield return new ValidationResult("Vrijeme se unosi u satima i minutama.", ["EndTime"]);
        }

        if (startTime.HasValue && endTime.HasValue && startTime.Value >= endTime.Value)
        {
            yield return new ValidationResult("Vrijeme početka mora biti prije vremena kraja.", ["EndTime"]);
        }
    }
}
