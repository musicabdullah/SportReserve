namespace SportReserve.Model.Constants;

public static class PagingRules
{
    public const int DefaultPageSize = 20;
    public const int MaxPageSize = 100;

    // Najveća stranica za koju (Page - 1) * PageSize ne prelazi int.MaxValue.
    public const int MaxPage = int.MaxValue / MaxPageSize;
}
