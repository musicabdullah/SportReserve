using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using SportReserve.Model.Constants;
using SportReserve.Tests.Auth;

namespace SportReserve.Tests.Crud;

public class BaseCrudEndpointsTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string Path = "/test-cities";

    private static readonly object ValidCity = new { name = "Mostar", postalCode = "88000", isActive = true };

    [Fact]
    public async Task User_CanRead_ButGetsForbiddenOnWrite()
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        using var list = await user.GetAsync(Path);
        using var insert = await user.PostAsJsonAsync(Path, ValidCity);
        using var update = await user.PutAsJsonAsync($"{Path}/1", ValidCity);
        using var delete = await user.DeleteAsync($"{Path}/1");

        Assert.Equal(HttpStatusCode.OK, list.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, insert.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, update.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, delete.StatusCode);
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized()
    {
        using var response = await fixture.Client.GetAsync(Path);

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task Admin_CreatesUpdatesAndDeletes()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var insert = await admin.PostAsJsonAsync(Path, new { name = "Trebinje", postalCode = "89000" });
        Assert.Equal(HttpStatusCode.Created, insert.StatusCode);
        var id = (await insert.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32();

        using var update = await admin.PutAsJsonAsync($"{Path}/{id}", new { name = "Trebinje grad", postalCode = "89000" });
        Assert.Equal(HttpStatusCode.OK, update.StatusCode);
        Assert.Equal("Trebinje grad", (await update.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("name").GetString());

        using var delete = await admin.DeleteAsync($"{Path}/{id}");
        Assert.Equal(HttpStatusCode.NoContent, delete.StatusCode);

        using var afterDelete = await admin.GetAsync($"{Path}/{id}");
        Assert.Equal(HttpStatusCode.NotFound, afterDelete.StatusCode);
    }

    [Fact]
    public async Task List_PageSizeOverMax_IsLimited()
    {
        using var user = await fixture.CreateClientAsync("mobile", "Mobile");

        var body = await user.GetFromJsonAsync<JsonElement>($"{Path}?pageSize=500");

        Assert.Equal(PagingRules.MaxPageSize, body.GetProperty("pageSize").GetInt32());
        Assert.Equal(1, body.GetProperty("page").GetInt32());
        Assert.Equal(JsonValueKind.Array, body.GetProperty("items").ValueKind);
    }

    [Fact]
    public async Task Insert_WithoutName_ReturnsFieldError()
    {
        using var admin = await fixture.CreateClientAsync("desktop", "Desktop");

        using var response = await admin.PostAsJsonAsync(Path, new { name = "", postalCode = "88000" });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Naziv je obavezan.", body.GetProperty("errors").GetProperty("name")[0].GetString());
    }
}
