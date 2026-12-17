using Microsoft.Data.SqlClient;
using SportReserve.Services.Configuration;

namespace SportReserve.Tests.Configuration;

public class DatabaseOptionsTests
{
    [Fact]
    public void ToConnectionString_ContainsEveryOptionAndTrustsServerCertificate()
    {
        var options = new DatabaseOptions
        {
            Host = "sqlserver",
            Port = 1433,
            Name = "230183",
            User = "sa",
            Password = "Lozinka!123",
        };

        var builder = new SqlConnectionStringBuilder(options.ToConnectionString());

        Assert.Equal("sqlserver,1433", builder.DataSource);
        Assert.Equal("230183", builder.InitialCatalog);
        Assert.Equal("sa", builder.UserID);
        Assert.Equal("Lozinka!123", builder.Password);
        Assert.True(builder.TrustServerCertificate);
    }

    [Fact]
    public void ToConnectionString_KeepsPasswordWithSeparatorCharactersIntact()
    {
        var options = new DatabaseOptions
        {
            Host = "localhost",
            Port = 1433,
            Name = "230183",
            User = "sa",
            Password = "a;b=c'd",
        };

        var builder = new SqlConnectionStringBuilder(options.ToConnectionString());

        Assert.Equal("a;b=c'd", builder.Password);
    }
}
