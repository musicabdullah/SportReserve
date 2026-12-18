using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using SportReserve.Services.Database;

namespace SportReserve.Tests.Database;

// Kontekst sa SQL Server modelom, ali bez konekcije: model se čita iz koda, a upis se zaustavlja prije baze.
internal static class TestDbContextFactory
{
    public static SportReserveDbContext Create() =>
        new(new DbContextOptionsBuilder<SportReserveDbContext>()
            .UseSqlServer("Server=unused")
            .AddInterceptors(new AuditInterceptor(), new SuppressSaveInterceptor())
            .Options);

    private sealed class SuppressSaveInterceptor : SaveChangesInterceptor
    {
        public override ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default) =>
            new(InterceptionResult<int>.SuppressWithResult(0));
    }
}
