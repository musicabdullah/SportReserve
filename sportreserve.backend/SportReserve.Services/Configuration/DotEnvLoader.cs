namespace SportReserve.Services.Configuration;

// U razvoju učita .env iz roota repoa. U Dockeru varijable dolaze kroz env_file, pa se loader ne pokreće.
public static class DotEnvLoader
{
    private const string FileName = ".env";
    private const string Development = "Development";

    public static void LoadIfDevelopment()
    {
        var environment = Environment.GetEnvironmentVariable(EnvVars.AspNetCoreEnvironment)
            ?? Environment.GetEnvironmentVariable(EnvVars.DotNetEnvironment);

        if (string.Equals(environment, Development, StringComparison.OrdinalIgnoreCase))
        {
            Load(Directory.GetCurrentDirectory());
        }
    }

    // Traži .env od startDirectory naviše. Postojeće varijable okruženja imaju prednost i ne prepisuju se.
    public static void Load(string startDirectory)
    {
        var path = FindFile(startDirectory);
        if (path is null)
        {
            return;
        }

        foreach (var rawLine in File.ReadAllLines(path))
        {
            var line = rawLine.Trim();
            if (line.Length == 0 || line.StartsWith('#'))
            {
                continue;
            }

            var separator = line.IndexOf('=');
            if (separator <= 0)
            {
                continue;
            }

            var key = line[..separator].Trim();
            var value = ParseValue(line[(separator + 1)..]);

            if (Environment.GetEnvironmentVariable(key) is null)
            {
                Environment.SetEnvironmentVariable(key, value);
            }
        }
    }

    // Isto kao Docker Compose env_file: vrijednost u navodnicima se uzima bez njih,
    // a kod vrijednosti bez navodnika " #" počinje komentar.
    private static string ParseValue(string raw)
    {
        var value = raw.Trim();

        if (value.Length >= 2 && (value[0] == '"' || value[0] == '\''))
        {
            var closing = value.IndexOf(value[0], 1);
            if (closing > 0)
            {
                return value[1..closing];
            }
        }

        var comment = value.IndexOf(" #", StringComparison.Ordinal);
        return comment >= 0 ? value[..comment].TrimEnd() : value;
    }

    private static string? FindFile(string startDirectory)
    {
        for (var directory = new DirectoryInfo(startDirectory); directory is not null; directory = directory.Parent)
        {
            var candidate = Path.Combine(directory.FullName, FileName);
            if (File.Exists(candidate))
            {
                return candidate;
            }
        }

        return null;
    }
}
