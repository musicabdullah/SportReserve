namespace SportReserve.Model.Constants;

public static class ProfileImageRules
{
    public const int MaxSizeBytes = 2 * 1024 * 1024;

    // Cijeli zahtjev, malo iznad granice slike, da i nešto veća slika dobije tačnu poruku.
    public const int MaxRequestBytes = 3 * 1024 * 1024;

    public const string RequiredMessage = "Slika je obavezna.";
    public const string SizeMessage = "Slika može imati najviše 2 MB.";
    public const string FormatMessage = "Slika mora biti u formatu JPEG ili PNG.";
}
