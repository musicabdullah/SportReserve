using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Model.Constants;
using SportReserve.Model.Enums;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Crud;

// Lista zapisa u upotrebi mora se poklapati s onim što brisanje stvarno odbija.
public class UsedIdsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    [Fact]
    public async Task UsedIds_MatchWhatDeleteRefuses()
    {
        var records = await AddRecordsAsync();
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        foreach (var (route, usedId, freeId) in records)
        {
            var ids = await admin.GetFromJsonAsync<int[]>($"{route}/used-ids?ids={usedId}&ids={freeId}&ids=999999");
            Assert.True(ids is [var id] && id == usedId, $"{route}: {string.Join(", ", ids!)}");

            using var refused = await admin.DeleteAsync($"{route}/{usedId}");
            using var deleted = await admin.DeleteAsync($"{route}/{freeId}");
            Assert.True(refused.StatusCode == HttpStatusCode.BadRequest, $"{route}: {refused.StatusCode}");
            Assert.True(deleted.StatusCode == HttpStatusCode.NoContent, $"{route}: {deleted.StatusCode}");
        }
    }

    [Theory]
    [InlineData(0, "Navedite bar jedan zapis.")]
    [InlineData(PagingRules.MaxPageSize + 1, "Odjednom se može provjeriti najviše 100 zapisa.")]
    public async Task UsedIds_WrongCount_IsRejected(int count, string message)
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.GetAsync(
            $"/cities/used-ids?{string.Join('&', Enumerable.Range(1, count).Select(id => $"ids={id}"))}");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(message, body.GetProperty("errors").GetProperty("ids")[0].GetString());
    }

    [Fact]
    public async Task UsedIds_ForUser_IsForbidden()
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await user.GetAsync("/cities/used-ids?ids=1");

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
    }

    // Za svaki resurs jedan zapis u upotrebi i jedan slobodan.
    private async Task<List<(string Route, int UsedId, int FreeId)>> AddRecordsAsync()
    {
        await using var context = fixture.CreateContext();
        var (city, freeCity) = AddPair(context, name => new City { Name = name, PostalCode = "88000" });
        var (sport, freeSport) = AddPair(context, name => new Sport { Name = name });
        var (surface, freeSurface) = AddPair(context, name => new SurfaceType { Name = name });
        var (type, freeType) = AddPair(context, name => new CourtType { Name = name });
        var (blockReason, freeBlockReason) = AddPair(context, name => new BlockReason { Name = name });
        var (cancellation, freeCancellation) = AddPair(context, name => new CancellationReason { Name = name });
        var (status, freeStatus) = AddPair(context, name => new ReservationStatus { Name = name, Color = "#475569" });
        var (role, freeRole) = AddPair(context, name => new Role { Name = name });
        var (facility, freeFacility) = AddPair(context, name => new SportsFacility
        {
            Name = name, Address = "Ulica 1", Phone = "036 000 000", WorkingHours = "08-22", City = city,
        });
        var (court, freeCourt) = AddPair(context, name => new Court
        {
            Name = name, Capacity = 10, SlotDurationMinutes = 60, Price = 50m,
            SportsFacility = facility, Sport = sport, SurfaceType = surface, CourtType = type,
        });

        var start = new DateTime(2027, 1, 10, 10, 0, 0, DateTimeKind.Utc);
        context.CourtBlocks.Add(new CourtBlock
        {
            Date = new DateOnly(2027, 1, 11), StartTime = new TimeOnly(8, 0), EndTime = new TimeOnly(9, 0),
            Court = court, BlockReason = blockReason,
        });
        var user = SqliteTestDatabase.NewUser("recepcija", role);
        context.Reservations.Add(new Reservation
        {
            ReservationNumber = "SR-USED", StartUtc = start, EndUtc = start.AddHours(1), Price = 50m, HoldExpiresUtc = start,
            User = user, Court = court, ReservationStatus = status,
            StatusHistory =
            [
                new ReservationStatusHistory
                {
                    Actor = StatusChangeActor.Admin, ChangedByUser = user, NewStatus = status, CancellationReason = cancellation,
                },
            ],
        });
        await context.SaveChangesAsync();

        return
        [
            ("/courts", court.Id, freeCourt.Id),
            ("/facilities", facility.Id, freeFacility.Id),
            ("/cities", city.Id, freeCity.Id),
            ("/sports", sport.Id, freeSport.Id),
            ("/surface-types", surface.Id, freeSurface.Id),
            ("/court-types", type.Id, freeType.Id),
            ("/block-reasons", blockReason.Id, freeBlockReason.Id),
            ("/cancellation-reasons", cancellation.Id, freeCancellation.Id),
            ("/reservation-statuses", status.Id, freeStatus.Id),
            ("/roles", role.Id, freeRole.Id),
        ];
    }

    private static (TEntity Used, TEntity Free) AddPair<TEntity>(SportReserveDbContext context, Func<string, TEntity> create)
        where TEntity : BaseEntity
    {
        var pair = (Used: create("U upotrebi"), Free: create("Slobodan"));
        context.AddRange(pair.Used, pair.Free);
        return pair;
    }
}
