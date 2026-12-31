using Microsoft.Data.SqlClient;
using SportReserve.Services.Database;

namespace SportReserve.Tests.Database;

public class DatabaseMigratorTests
{
    [Fact]
    public async Task IsSqlServerUnavailable_SqlException_ReturnsTrue()
    {
        var sqlException = await CreateSqlExceptionAsync();

        Assert.True(DatabaseMigrator.IsSqlServerUnavailable(sqlException));
    }

    [Fact]
    public async Task IsSqlServerUnavailable_SqlExceptionWrappedByEf_ReturnsTrue()
    {
        var wrapped = new InvalidOperationException("transient failure", await CreateSqlExceptionAsync());

        Assert.True(DatabaseMigrator.IsSqlServerUnavailable(wrapped));
    }

    [Fact]
    public void IsSqlServerUnavailable_OtherException_ReturnsFalse()
    {
        var modelError = new InvalidOperationException("The model has pending changes.");

        Assert.False(DatabaseMigrator.IsSqlServerUnavailable(modelError));
    }

    // SqlException nema javni konstruktor, pa se pravi stvarnim pokušajem konekcije na port na kojem niko ne sluša.
    private static async Task<SqlException> CreateSqlExceptionAsync()
    {
        var connectionString = new SqlConnectionStringBuilder
        {
            DataSource = "127.0.0.1,1",
            ConnectTimeout = 1,
            ConnectRetryCount = 0,
            Encrypt = false,
        }.ConnectionString;

        await using var connection = new SqlConnection(connectionString);
        return await Assert.ThrowsAsync<SqlException>(() => connection.OpenAsync());
    }
}
