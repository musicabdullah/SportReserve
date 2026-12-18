using SportReserve.Services.Database;

namespace SportReserve.Tests.Database;

public class UtcDateTimeConverterTests
{
    private static readonly DateTime Noon = new(2026, 7, 1, 12, 0, 0);
    private readonly UtcDateTimeConverter _converter = new();

    [Fact]
    public void Write_LocalTime_IsConvertedToUtc()
    {
        var local = DateTime.SpecifyKind(Noon, DateTimeKind.Local);

        var written = Assert.IsType<DateTime>(_converter.ConvertToProvider(local));

        Assert.Equal(local.ToUniversalTime(), written);
        Assert.Equal(DateTimeKind.Utc, written.Kind);
    }

    [Fact]
    public void Write_UtcTime_IsUnchanged()
    {
        var utc = DateTime.SpecifyKind(Noon, DateTimeKind.Utc);

        Assert.Equal(utc, _converter.ConvertToProvider(utc));
    }

    [Fact]
    public void Read_TimeWithoutKind_IsMarkedAsUtc()
    {
        var read = Assert.IsType<DateTime>(_converter.ConvertFromProvider(Noon));

        Assert.Equal(Noon, read);
        Assert.Equal(DateTimeKind.Utc, read.Kind);
    }
}
