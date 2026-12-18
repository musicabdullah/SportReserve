using Microsoft.EntityFrameworkCore;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Database;

public class SportReserveDbContext(DbContextOptions<SportReserveDbContext> options) : DbContext(options)
{
    public DbSet<Role> Roles => Set<Role>();
    public DbSet<City> Cities => Set<City>();
    public DbSet<Sport> Sports => Set<Sport>();
    public DbSet<SurfaceType> SurfaceTypes => Set<SurfaceType>();
    public DbSet<CourtType> CourtTypes => Set<CourtType>();
    public DbSet<ReservationStatus> ReservationStatuses => Set<ReservationStatus>();
    public DbSet<CancellationReason> CancellationReasons => Set<CancellationReason>();
    public DbSet<BlockReason> BlockReasons => Set<BlockReason>();

    public DbSet<User> Users => Set<User>();
    public DbSet<SportsFacility> SportsFacilities => Set<SportsFacility>();
    public DbSet<Court> Courts => Set<Court>();
    public DbSet<CourtSchedule> CourtSchedules => Set<CourtSchedule>();
    public DbSet<CourtBlock> CourtBlocks => Set<CourtBlock>();
    public DbSet<Reservation> Reservations => Set<Reservation>();
    public DbSet<ReservationStatusHistory> ReservationStatusHistory => Set<ReservationStatusHistory>();
    public DbSet<PasswordResetCode> PasswordResetCodes => Set<PasswordResetCode>();
    public DbSet<RevokedToken> RevokedTokens => Set<RevokedToken>();
    public DbSet<FacilityView> FacilityViews => Set<FacilityView>();
    public DbSet<EmailNotification> EmailNotifications => Set<EmailNotification>();

    protected override void ConfigureConventions(ModelConfigurationBuilder configurationBuilder) =>
        configurationBuilder.Properties<DateTime>().HaveConversion<UtcDateTimeConverter>();

    protected override void OnModelCreating(ModelBuilder modelBuilder) =>
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(SportReserveDbContext).Assembly);
}
