using SportReserve.Services.Security;

namespace SportReserve.Tests.Security;

public class PasswordHasherTests
{
    private const int ColumnLength = 128;

    [Fact]
    public void Verify_CorrectValue_ReturnsTrue()
    {
        var (hash, salt) = PasswordHasher.Hash("test");

        Assert.True(PasswordHasher.Verify("test", hash, salt));
    }

    [Theory]
    [InlineData("Test")]
    [InlineData("test ")]
    [InlineData("")]
    public void Verify_WrongValue_ReturnsFalse(string value)
    {
        var (hash, salt) = PasswordHasher.Hash("test");

        Assert.False(PasswordHasher.Verify(value, hash, salt));
    }

    [Fact]
    public void Hash_SameValueTwice_GivesDifferentSaltAndHash()
    {
        var first = PasswordHasher.Hash("test");
        var second = PasswordHasher.Hash("test");

        Assert.NotEqual(first.Salt, second.Salt);
        Assert.NotEqual(first.Hash, second.Hash);
    }

    [Fact]
    public void Hash_FitsInDatabaseColumns()
    {
        var (hash, salt) = PasswordHasher.Hash("test");

        Assert.InRange(hash.Length, 1, ColumnLength);
        Assert.InRange(salt.Length, 1, ColumnLength);
    }
}
