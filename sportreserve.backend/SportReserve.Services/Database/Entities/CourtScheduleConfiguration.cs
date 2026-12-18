using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace SportReserve.Services.Database.Entities;

public class CourtScheduleConfiguration : IEntityTypeConfiguration<CourtSchedule>
{
    public void Configure(EntityTypeBuilder<CourtSchedule> builder)
    {
        // Dva intervala s istim početkom se uvijek preklapaju. Ostala preklapanja provjerava servis.
        builder.HasIndex(schedule => new { schedule.CourtId, schedule.DayOfWeek, schedule.StartTime }).IsUnique();

        builder.HasOne(schedule => schedule.Court).WithMany(court => court.Schedules)
            .HasForeignKey(schedule => schedule.CourtId).OnDelete(DeleteBehavior.Restrict);

        builder.ToTable(table =>
        {
            table.HasCheckConstraint("CK_CourtSchedules_DayOfWeek", "[DayOfWeek] BETWEEN 0 AND 6");
            table.HasCheckConstraint("CK_CourtSchedules_Time", "[StartTime] < [EndTime]");
        });
    }
}
