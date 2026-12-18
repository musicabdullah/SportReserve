using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace SportReserve.Services.Database;

// Sva vremena u bazi su UTC. Lokalno vrijeme se pri upisu pretvara u UTC, a pročitano se označava kao UTC,
// jer SQL Server ne pamti vremensku zonu.
public class UtcDateTimeConverter() : ValueConverter<DateTime, DateTime>(
    value => value.Kind == DateTimeKind.Local ? value.ToUniversalTime() : value,
    value => DateTime.SpecifyKind(value, DateTimeKind.Utc));
