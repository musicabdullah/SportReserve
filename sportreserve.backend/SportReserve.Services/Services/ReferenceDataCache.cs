using System.Collections.Concurrent;
using Microsoft.Extensions.Caching.Memory;

namespace SportReserve.Services.Services;

// Šifarnici se čitaju na skoro svaki zahtjev, a mijenjaju rijetko. Izmjena kroz servis poveća verziju entiteta,
// pa se stari unosi više ne čitaju i sami isteknu.
public class ReferenceDataCache(IMemoryCache cache)
{
    // Sigurnosna mreža za izmjene mimo servisa (seed, ručni SQL).
    private static readonly TimeSpan CacheDuration = TimeSpan.FromMinutes(10);

    private readonly ConcurrentDictionary<Type, int> _versions = new();

    public async Task<T> GetOrCreateAsync<TEntity, T>(string key, Func<Task<T>> factory) =>
        (await cache.GetOrCreateAsync(CacheKey<TEntity, T>(key), entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = CacheDuration;
            return factory();
        }))!;

    public void Invalidate<TEntity>() => _versions.AddOrUpdate(typeof(TEntity), 1, (_, version) => version + 1);

    // Tip rezultata je dio ključa, pa dva servisa nad istim entitetom s različitim DTO-om ne dijele unos.
    private (string Prefix, Type Entity, int Version, Type Result, string Key) CacheKey<TEntity, T>(string key) =>
        ("reference", typeof(TEntity), _versions.GetValueOrDefault(typeof(TEntity)), typeof(T), key);
}
