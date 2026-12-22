using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Facilities;

public class FacilityEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    [Theory]
    [InlineData("/facilities")]
    [InlineData("/courts")]
    [InlineData("/court-schedules")]
    [InlineData("/court-blocks")]
    public async Task User_CannotReadOrWriteAdminRoutes(string route)
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var list = await user.GetAsync(route);
        using var insert = await user.PostAsJsonAsync(route, new { name = "Novi" });

        Assert.Equal(HttpStatusCode.Forbidden, list.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, insert.StatusCode);
    }

    [Fact]
    public async Task PublicList_IsForSignedInUsersOnly()
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var forUser = await user.GetAsync("/facilities/public");
        using var anonymous = await fixture.Client.GetAsync("/facilities/public");

        Assert.Equal(HttpStatusCode.OK, forUser.StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, anonymous.StatusCode);
    }

    [Fact]
    public async Task Admin_CreatesFacilityAndCourt_ThenUserSeesIt_AndInactiveIsNotFound()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");
        var cityId = await CreateAsync(admin, "/cities", new { name = "Bihać", postalCode = "77000" });
        var sportId = await CreateAsync(admin, "/sports", new { name = "Squash" });
        var surfaceId = await CreateAsync(admin, "/surface-types", new { name = "Drvo" });
        var typeId = await CreateAsync(admin, "/court-types", new { name = "Dvorana" });

        using var facilityResponse = await admin.PostAsJsonAsync("/facilities", new
        {
            name = "Squash centar", address = "Una 1", phone = "037 000 000", workingHours = "08-22", cityId,
        });
        var facility = await facilityResponse.Content.ReadFromJsonAsync<JsonElement>();
        var facilityId = facility.GetProperty("id").GetInt32();
        var court = new
        {
            name = "Teren A", sportsFacilityId = facilityId, sportId, surfaceTypeId = surfaceId, courtTypeId = typeId,
            capacity = 2, slotDurationMinutes = 60, price = 12.5m,
        };
        using var courtResponse = await admin.PostAsJsonAsync("/courts", court);
        using var details = await user.GetAsync($"/facilities/public/{facilityId}");

        Assert.Equal(HttpStatusCode.Created, facilityResponse.StatusCode);
        Assert.Equal("Bihać", facility.GetProperty("cityName").GetString());
        Assert.Equal(HttpStatusCode.Created, courtResponse.StatusCode);
        Assert.Equal(HttpStatusCode.OK, details.StatusCode);

        using var deactivate = await admin.PutAsJsonAsync($"/facilities/{facilityId}", new
        {
            name = "Squash centar", address = "Una 1", phone = "037 000 000", workingHours = "08-22", cityId, isActive = false,
        });
        using var hidden = await user.GetAsync($"/facilities/public/{facilityId}");

        Assert.Equal(HttpStatusCode.OK, deactivate.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, hidden.StatusCode);
    }

    [Fact]
    public async Task Court_WithUnsupportedDuration_IsBadRequestOnField()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync("/courts", new
        {
            name = "Teren", sportsFacilityId = 1, sportId = 1, surfaceTypeId = 1, courtTypeId = 1,
            capacity = 2, slotDurationMinutes = 45, price = 10m,
        });
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal(
            "Trajanje termina mora biti 30, 60 ili 90 minuta.",
            body.GetProperty("errors").GetProperty("slotDurationMinutes")[0].GetString());
    }

    [Fact]
    public async Task Facility_WithInvalidPhone_IsBadRequestOnField()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync("/facilities", new
        {
            name = "Objekat", address = "Ulica 1", phone = "abc", workingHours = "08-22", cityId = 1,
        });

        await AssertFieldErrorAsync(response, "phone", "Telefon mora imati 8 do 15 cifara, npr. 061 123 456 ili +387 61 123 456.");
    }

    [Fact]
    public async Task Court_WithMoreThanTwoDecimals_IsBadRequestOnPrice()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync("/courts", new
        {
            name = "Teren", sportsFacilityId = 1, sportId = 1, surfaceTypeId = 1, courtTypeId = 1,
            capacity = 2, slotDurationMinutes = 60, price = 12.345m,
        });

        await AssertFieldErrorAsync(response, "price", "Cijena termina može imati najviše 2 decimale.");
    }

    // Binder sam odbija vrijednost koja nije u enumu, pa se ne sortira tiho po nazivu.
    [Fact]
    public async Task PublicList_WithUnknownSort_IsBadRequestOnField()
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await user.GetAsync("/facilities/public?sortBy=99");
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.True(body.GetProperty("errors").TryGetProperty("sortBy", out _));
    }

    private static async Task AssertFieldErrorAsync(HttpResponseMessage response, string field, string message)
    {
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal(message, body.GetProperty("errors").GetProperty(field)[0].GetString());
    }

    private static async Task<int> CreateAsync(HttpClient admin, string route, object body)
    {
        using var response = await admin.PostAsJsonAsync(route, body);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32();
    }
}
