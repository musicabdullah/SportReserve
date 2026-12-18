using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace SportReserve.Services.Database;

// SQL Server ne pamti vremensku zonu, pa pročitano vrijeme nema Kind. Sva vremena u bazi su UTC i tako se i označavaju.
public class UtcDateTimeConverter() : ValueConverter<DateTime, DateTime>(
    value => value,
    value => DateTime.SpecifyKind(value, DateTimeKind.Utc));
