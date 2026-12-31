namespace SportReserve.Model.Constants;

public static class FacilityViewRules
{
    // Ponovno otvaranje istog objekta u ovom periodu se ne bilježi, da osvježavanje ekrana ne napuhava preporuke.
    public const int DeduplicationMinutes = 30;
}
