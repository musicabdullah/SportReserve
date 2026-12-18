using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Metadata;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Tests.Database;

public class DatabaseModelTests
{
    private static readonly string[] ExpectedTables =
    [
        "BlockReasons", "CancellationReasons", "Cities", "CourtBlocks", "CourtSchedules", "CourtTypes", "Courts",
        "EmailNotifications", "FacilityViews", "PasswordResetCodes", "ReservationStatusHistory", "ReservationStatuses",
        "Reservations", "RevokedTokens", "Roles", "Sports", "SportsFacilities", "SurfaceTypes", "Users",
    ];

    private static readonly string[] ExpectedCheckConstraints =
    [
        "CK_CourtBlocks_Time", "CK_CourtSchedules_DayOfWeek", "CK_CourtSchedules_Time", "CK_Courts_Capacity",
        "CK_Courts_Price", "CK_Courts_SlotDurationMinutes", "CK_EmailNotifications_Attempts",
        "CK_EmailNotifications_Status", "CK_EmailNotifications_Type", "CK_PasswordResetCodes_FailedAttempts",
        "CK_ReservationStatusHistory_Actor", "CK_ReservationStatusHistory_ChangedByUser",
        "CK_ReservationStatuses_CancelledHasNoValue", "CK_ReservationStatuses_CodeOnlyForSystem",
        "CK_Reservations_Price", "CK_Reservations_Time", "CK_Users_ProfileImage",
    ];

    private readonly IModel _model;

    public DatabaseModelTests()
    {
        using var context = TestDbContextFactory.Create();
        _model = context.GetService<IDesignTimeModel>().Model;
    }

    [Fact]
    public void Model_ContainsExpectedTables()
    {
        var tables = _model.GetEntityTypes().Select(entity => entity.GetTableName()!);

        Assert.Equal(ExpectedTables.Order(StringComparer.Ordinal), tables.Order(StringComparer.Ordinal));
    }

    [Fact]
    public void Model_EveryForeignKeyIsRestrict()
    {
        var foreignKeys = _model.GetEntityTypes().SelectMany(entity => entity.GetForeignKeys()).ToList();

        Assert.NotEmpty(foreignKeys);
        Assert.All(foreignKeys, foreignKey => Assert.Equal(DeleteBehavior.Restrict, foreignKey.DeleteBehavior));
    }

    [Fact]
    public void Model_EveryTableIsConnectedByForeignKey()
    {
        Assert.All(_model.GetEntityTypes(), entity =>
            Assert.True(
                entity.GetForeignKeys().Any() || entity.GetReferencingForeignKeys().Any(),
                $"Tabela {entity.GetTableName()} nije povezana nijednim stranim ključem."));
    }

    [Fact]
    public void Reservations_HaveUniqueIndexForActiveSlots()
    {
        var reservation = _model.FindEntityType(typeof(Reservation))!;

        var index = Assert.Single(reservation.GetIndexes(), index =>
            index.Properties.Select(property => property.Name)
                .SequenceEqual([nameof(Reservation.CourtId), nameof(Reservation.StartUtc)]));

        Assert.True(index.IsUnique);
        Assert.Equal("[HoldsSlot] = 1", index.GetFilter());
    }

    [Theory]
    [InlineData(typeof(Court))]
    [InlineData(typeof(Reservation))]
    public void Price_IsDecimalWithTwoDecimals(Type entityType)
    {
        var price = _model.FindEntityType(entityType)!.FindProperty("Price")!;

        Assert.Equal("decimal(10,2)", price.GetColumnType());
    }

    [Fact]
    public void Model_EveryDateTimeIsReadAsUtc()
    {
        var dateTimes = _model.GetEntityTypes()
            .SelectMany(entity => entity.GetProperties())
            .Where(property => property.ClrType == typeof(DateTime) || property.ClrType == typeof(DateTime?))
            .ToList();

        Assert.NotEmpty(dateTimes);
        Assert.All(dateTimes, property =>
            Assert.IsType<UtcDateTimeConverter>(property.GetTypeMapping().Converter));
    }

    [Fact]
    public void Model_ContainsExpectedCheckConstraints()
    {
        var constraints = _model.GetEntityTypes()
            .SelectMany(entity => entity.GetCheckConstraints())
            .Select(constraint => constraint.Name!);

        Assert.Equal(ExpectedCheckConstraints.Order(StringComparer.Ordinal), constraints.Order(StringComparer.Ordinal));
    }

    // Pada kad se entitet promijeni, a migracija se zaboravi napraviti.
    [Fact]
    public void Migrations_MatchModel()
    {
        using var context = TestDbContextFactory.Create();

        Assert.False(context.Database.HasPendingModelChanges());
    }
}
