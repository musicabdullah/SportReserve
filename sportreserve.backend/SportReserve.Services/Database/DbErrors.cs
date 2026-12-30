using Microsoft.EntityFrameworkCore;

namespace SportReserve.Services.Database;

// Greške se prepoznaju po tekstu, jer SQL Server i SQLite (testovi) nemaju zajednički kod greške.
internal static class DbErrors
{
    // SQL Server: "Cannot insert duplicate key row ... with unique index 'IX_Reservations_CourtId_StartUtc'",
    // SQLite: "UNIQUE constraint failed: Reservations.CourtId, Reservations.StartUtc".
    public static bool IsUniqueViolation(DbUpdateException exception, string column) =>
        exception is not DbUpdateConcurrencyException
        && Contains(exception, "unique")
        && exception.InnerException!.Message.Contains(column, StringComparison.Ordinal);

    // Unique indeks ili strani ključ. SQL Server strani ključ pri brisanju zove "REFERENCE constraint".
    public static bool IsConstraintViolation(DbUpdateException exception) =>
        Contains(exception, "unique")
        || Contains(exception, "FOREIGN KEY constraint")
        || Contains(exception, "REFERENCE constraint");

    private static bool Contains(DbUpdateException exception, string text) =>
        exception.InnerException?.Message.Contains(text, StringComparison.OrdinalIgnoreCase) == true;
}
