namespace SportReserve.Services.Security;

// Tip slike iz prvih bajtova fajla: naziv, ekstenziju i Content-Type klijent može poslati kakve hoće.
public static class ImageSignatures
{
    private const string Jpeg = "image/jpeg";
    private const string Png = "image/png";

    private static ReadOnlySpan<byte> JpegSignature => [0xFF, 0xD8, 0xFF];
    private static ReadOnlySpan<byte> PngSignature => [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

    public static string? DetectContentType(ReadOnlySpan<byte> content)
    {
        if (content.StartsWith(JpegSignature))
        {
            return Jpeg;
        }

        return content.StartsWith(PngSignature) ? Png : null;
    }
}
