using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Services.Database.Entities;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Users;

// Baza je zajednička za sve testove klase, pa svaki test koji nešto mijenja pravi svog korisnika.
public class ProfileEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3];
    private static readonly byte[] Jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 4, 5, 6];

    [Fact]
    public async Task UpdateProfile_ChangesOnlySentPersonalData()
    {
        using var client = await CreateUserAsync("profil.izmjena");
        var before = await GetProfileAsync(client);

        using var response = await client.PutAsJsonAsync("/users/me", new
        {
            firstName = " Test ",
            lastName = "Korisnik",
            phone = "062 111 222",
            email = "tudji@example.com",
            username = "tudji",
            role = AppRoles.Admin,
        });

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var after = await GetProfileAsync(client);
        Assert.Equal("062 111 222", after.GetProperty("phone").GetString());
        foreach (var field in new[] { "firstName", "lastName", "username", "email", "role", "registeredAt" })
        {
            Assert.Equal(before.GetProperty(field).GetString(), after.GetProperty(field).GetString());
        }

        await using var context = fixture.CreateContext();
        Assert.NotNull(await context.Users.Where(user => user.Username == "profil.izmjena").Select(user => user.ModifiedAt).SingleAsync());
    }

    [Theory]
    [InlineData("firstName", " ", "Ime je obavezno.")]
    [InlineData("lastName", "", "Prezime je obavezno.")]
    [InlineData("phone", "061-abc", "Telefon mora imati")]
    public async Task UpdateProfile_InvalidField_ReturnsMessageForThatField(string field, string value, string message)
    {
        using var client = await fixture.CreateClientAsync("mobile", "Mobile");
        var request = new Dictionary<string, object> { ["firstName"] = "Test", ["lastName"] = "Korisnik", ["phone"] = "061 000 000" };
        request[field] = value;

        using var response = await client.PutAsJsonAsync("/users/me", request);

        await AssertFieldErrorAsync(response, field, message);
    }

    [Fact]
    public async Task UpdateProfile_InactiveCity_IsRejectedOnlyWhenChanged()
    {
        using var client = await CreateUserAsync("profil.grad");
        var city = new City { Name = "Konjic", PostalCode = "88400" };
        var inactive = new City { Name = "Jablanica", PostalCode = "88420", IsActive = false };
        await using (var context = fixture.CreateContext())
        {
            context.AddRange(city, inactive);
            await context.SaveChangesAsync();
        }

        using var rejected = await UpdateCityAsync(client, inactive.Id);
        await AssertFieldErrorAsync(rejected, "cityId", "Izabrani grad ne postoji ili nije aktivan.");

        using var accepted = await UpdateCityAsync(client, city.Id);
        Assert.Equal("Konjic", (await accepted.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("cityName").GetString());

        await using (var context = fixture.CreateContext())
        {
            await context.Cities.Where(entity => entity.Id == city.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(entity => entity.IsActive, false));
        }

        using var unchanged = await UpdateCityAsync(client, city.Id);
        Assert.Equal(HttpStatusCode.OK, unchanged.StatusCode);

        using var cleared = await UpdateCityAsync(client, null);
        Assert.Equal(JsonValueKind.Null, (await cleared.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("cityId").ValueKind);
    }

    [Fact]
    public async Task ChangePassword_WrongCurrent_IsFieldErrorAndKeepsOldPassword()
    {
        using var client = await CreateUserAsync("lozinka.pogresna");

        using var response = await ChangePasswordAsync(client, "pogresna1", "NovaLozinka1");

        await AssertFieldErrorAsync(response, "currentPassword", "Trenutna lozinka nije ispravna.");
        Assert.Equal(HttpStatusCode.OK, await LoginStatusAsync("lozinka.pogresna", SqliteTestDatabase.Password));
    }

    [Fact]
    public async Task ChangePassword_Correct_OnlyNewPasswordWorks()
    {
        using var client = await CreateUserAsync("lozinka.nova");

        using var response = await ChangePasswordAsync(client, SqliteTestDatabase.Password, "NovaLozinka1");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        Assert.Equal(HttpStatusCode.OK, await LoginStatusAsync("lozinka.nova", "NovaLozinka1"));
        Assert.Equal(HttpStatusCode.BadRequest, await LoginStatusAsync("lozinka.nova", SqliteTestDatabase.Password));
    }

    [Theory]
    [InlineData("kratka1", "kratka1", "newPassword", "Lozinka mora imati")]
    [InlineData("NovaLozinka1", "Drugacija1", "confirmPassword", "Lozinke se ne podudaraju.")]
    public async Task ChangePassword_InvalidNew_ReturnsMessageForThatField(string password, string confirm, string field, string message)
    {
        using var client = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await ChangePasswordAsync(client, SqliteTestDatabase.Password, password, confirm);

        await AssertFieldErrorAsync(response, field, message);
    }

    [Fact]
    public async Task Image_UploadedAndReplaced_ReturnsSameBytes()
    {
        using var client = await CreateUserAsync("slika.vlasnik");
        Assert.False((await GetProfileAsync(client)).GetProperty("hasImage").GetBoolean());

        foreach (var (content, type) in new[] { (Png, "image/png"), (Jpeg, "image/jpeg") })
        {
            using var upload = await UploadAsync(client, content, type);
            Assert.Equal(HttpStatusCode.NoContent, upload.StatusCode);

            using var image = await client.GetAsync("/users/me/image");
            Assert.Equal(type, image.Content.Headers.ContentType?.MediaType);
            Assert.Equal(content, await image.Content.ReadAsByteArrayAsync());
        }

        Assert.True((await GetProfileAsync(client)).GetProperty("hasImage").GetBoolean());
    }

    public static TheoryData<byte[], string, string> InvalidImages => new()
    {
        { Encoding.UTF8.GetBytes("Ovo nije slika."), "image/jpeg", ProfileImageRules.FormatMessage },
        { Png, "image/jpeg", ProfileImageRules.FormatMessage },
        { Png, "application/pdf", ProfileImageRules.FormatMessage },
        { [], "image/jpeg", ProfileImageRules.FormatMessage },
        { [.. Jpeg, .. new byte[ProfileImageRules.MaxSizeBytes]], "image/jpeg", ProfileImageRules.SizeMessage },
    };

    [Theory]
    [MemberData(nameof(InvalidImages))]
    public async Task Image_InvalidFile_IsRejected(byte[] content, string type, string message)
    {
        using var client = await fixture.CreateClientAsync("mobile", "Mobile");

        using var response = await UploadAsync(client, content, type);

        await AssertFieldErrorAsync(response, "image", message);
        Assert.False((await GetProfileAsync(client)).GetProperty("hasImage").GetBoolean());
    }

    [Fact]
    public async Task Image_MissingFile_IsRequired()
    {
        using var client = await fixture.CreateClientAsync("mobile", "Mobile");
        using var form = new MultipartFormDataContent { { new StringContent("x"), "drugo" } };

        using var response = await client.PutAsync("/users/me/image", form);

        await AssertFieldErrorAsync(response, "image", ProfileImageRules.RequiredMessage);
    }

    [Fact]
    public async Task Image_OfOtherUser_IsOnlyForAdmin()
    {
        using var owner = await CreateUserAsync("slika.tudja");
        using var upload = await UploadAsync(owner, Png, "image/png");
        await using var context = fixture.CreateContext();
        var ownerId = await context.Users.Where(user => user.Username == "slika.tudja").Select(user => user.Id).SingleAsync();
        using var other = await fixture.CreateClientAsync("mobile", "Mobile");
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        Assert.Equal(HttpStatusCode.Forbidden, await StatusAsync(other, $"/users/{ownerId}/image"));
        Assert.Equal(HttpStatusCode.Unauthorized, await StatusAsync(fixture.Client, $"/users/{ownerId}/image"));
        Assert.Equal(HttpStatusCode.NotFound, await StatusAsync(other, "/users/me/image"));
        Assert.Equal(Png, await admin.GetByteArrayAsync($"/users/{ownerId}/image"));
    }

    private async Task<HttpClient> CreateUserAsync(string username)
    {
        await using var context = fixture.CreateContext();
        context.Users.Add(SqliteTestDatabase.NewUser(username, await context.Roles.SingleAsync(role => role.Name == AppRoles.User)));
        await context.SaveChangesAsync();
        return await fixture.CreateClientAsync(username, "Mobile");
    }

    private async Task<HttpStatusCode> LoginStatusAsync(string username, string password)
    {
        using var response = await fixture.Client.PostAsJsonAsync(
            "/auth/login", new { usernameOrEmail = username, password, clientApp = "Mobile" });
        return response.StatusCode;
    }

    private static async Task<HttpStatusCode> StatusAsync(HttpClient client, string path)
    {
        using var response = await client.GetAsync(path);
        return response.StatusCode;
    }

    private static Task<JsonElement> GetProfileAsync(HttpClient client) => client.GetFromJsonAsync<JsonElement>("/users/me");

    private static Task<HttpResponseMessage> UpdateCityAsync(HttpClient client, int? cityId) =>
        client.PutAsJsonAsync("/users/me", new { firstName = "Test", lastName = "Korisnik", phone = "061 000 000", cityId });

    private static Task<HttpResponseMessage> ChangePasswordAsync(HttpClient client, string current, string password, string? confirm = null) =>
        client.PutAsJsonAsync("/users/me/password", new { currentPassword = current, newPassword = password, confirmPassword = confirm ?? password });

    // Naziv je uvijek slika.jpg: o tipu ne smije odlučivati ekstenzija.
    private static async Task<HttpResponseMessage> UploadAsync(HttpClient client, byte[] content, string type)
    {
        var file = new ByteArrayContent(content);
        file.Headers.ContentType = new MediaTypeHeaderValue(type);
        using var form = new MultipartFormDataContent { { file, "image", "slika.jpg" } };
        return await client.PutAsync("/users/me/image", form);
    }

    private static async Task AssertFieldErrorAsync(HttpResponseMessage response, string field, string message)
    {
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var errors = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors");
        Assert.StartsWith(message, errors.GetProperty(field)[0].GetString());
    }
}
