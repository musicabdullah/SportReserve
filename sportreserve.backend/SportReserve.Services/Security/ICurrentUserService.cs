namespace SportReserve.Services.Security;

// Prijavljeni korisnik, uvijek iz tokena. Implementacija je u API-ju, jer Worker nema HTTP zahtjev.
public interface ICurrentUserService
{
    int UserId { get; }
    Guid TokenId { get; }
    DateTime TokenExpiresUtc { get; }
}
