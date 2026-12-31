using SportReserve.Services.Configuration;

namespace SportReserve.Tests.Configuration;

public class DotEnvLoaderTests : IDisposable
{
    private readonly string _root = Directory.CreateTempSubdirectory("sportreserve-dotenv-").FullName;
    private readonly string _prefix = "SR_TEST_" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant() + "_";

    [Fact]
    public void Load_ReadsFileFromParentDirectory()
    {
        File.WriteAllLines(Path.Combine(_root, ".env"),
        [
            "# komentar",
            "",
            $"{_prefix}PLAIN=vrijednost",
            $"{_prefix}WITH_EQUALS=a=b=c",
            "linija-bez-znaka-jednako",
            $"{_prefix}DOUBLE_QUOTED=\"a b # nije komentar\"",
            $"{_prefix}SINGLE_QUOTED='c d'",
            $"{_prefix}INLINE_COMMENT=vrijednost # komentar",
        ]);
        var nested = Directory.CreateDirectory(Path.Combine(_root, "a", "b")).FullName;

        DotEnvLoader.Load(nested);

        Assert.Equal("vrijednost", Environment.GetEnvironmentVariable($"{_prefix}PLAIN"));
        Assert.Equal("a=b=c", Environment.GetEnvironmentVariable($"{_prefix}WITH_EQUALS"));
        Assert.Equal("a b # nije komentar", Environment.GetEnvironmentVariable($"{_prefix}DOUBLE_QUOTED"));
        Assert.Equal("c d", Environment.GetEnvironmentVariable($"{_prefix}SINGLE_QUOTED"));
        Assert.Equal("vrijednost", Environment.GetEnvironmentVariable($"{_prefix}INLINE_COMMENT"));
    }

    [Fact]
    public void Load_DoesNotOverrideExistingVariable()
    {
        Environment.SetEnvironmentVariable($"{_prefix}EXISTING", "iz-okruzenja");
        File.WriteAllText(Path.Combine(_root, ".env"), $"{_prefix}EXISTING=iz-fajla");

        DotEnvLoader.Load(_root);

        Assert.Equal("iz-okruzenja", Environment.GetEnvironmentVariable($"{_prefix}EXISTING"));
    }

    [Fact]
    public void Load_WithoutFile_DoesNothing()
    {
        var empty = Directory.CreateDirectory(Path.Combine(_root, "prazno")).FullName;

        var exception = Record.Exception(() => DotEnvLoader.Load(empty));

        Assert.Null(exception);
    }

    public void Dispose()
    {
        foreach (var suffix in new[] { "PLAIN", "WITH_EQUALS", "EXISTING", "DOUBLE_QUOTED", "SINGLE_QUOTED", "INLINE_COMMENT" })
        {
            Environment.SetEnvironmentVariable(_prefix + suffix, null);
        }

        Directory.Delete(_root, recursive: true);
        GC.SuppressFinalize(this);
    }
}
