using System.Reflection;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SportReserve.API.Controllers;
using SportReserve.Model.Constants;

namespace SportReserve.Tests.Controllers;

public class ControllerAuthorizationTests
{
    private static readonly Type[] Controllers = typeof(AuthController).Assembly.GetTypes()
        .Where(type => type.IsSubclassOf(typeof(ControllerBase)) && !type.IsAbstract)
        .ToArray();

    [Fact]
    public void EveryController_RequiresAuthorization()
    {
        Assert.NotEmpty(Controllers);
        Assert.All(Controllers, controller => Assert.True(
            controller.IsDefined(typeof(AuthorizeAttribute), inherit: true), $"{controller.Name} nema [Authorize]."));
    }

    [Fact]
    public void OnlyAuthFlow_IsAnonymous()
    {
        Assert.DoesNotContain(Controllers, controller => controller.IsDefined(typeof(AllowAnonymousAttribute), inherit: true));

        var anonymous = Controllers
            .SelectMany(controller => controller.GetMethods(BindingFlags.Instance | BindingFlags.Public))
            .Where(method => method.IsDefined(typeof(AllowAnonymousAttribute), inherit: true))
            .Select(method => $"{method.DeclaringType!.Name}.{method.Name}")
            .Order();

        Assert.Equal(
            ["AuthController.ForgotPassword", "AuthController.Login", "AuthController.Register", "AuthController.ResetPassword"],
            anonymous);
    }

    [Theory]
    [InlineData("Insert")]
    [InlineData("Update")]
    [InlineData("Delete")]
    [InlineData("GetUsedIds")]
    public void BaseCrudAdminActions_RequireAdmin(string action)
    {
        var authorize = typeof(BaseCRUDController<,,,>).GetMethod(action)!.GetCustomAttribute<AuthorizeAttribute>();

        Assert.Equal(AppRoles.Admin, authorize?.Roles);
    }

    [Theory]
    [InlineData(typeof(RolesController))]
    [InlineData(typeof(FacilitiesController))]
    [InlineData(typeof(CourtsController))]
    [InlineData(typeof(CourtSchedulesController))]
    [InlineData(typeof(CourtBlocksController))]
    [InlineData(typeof(AdminReservationsController))]
    [InlineData(typeof(AdminUsersController))]
    [InlineData(typeof(DashboardController))]
    [InlineData(typeof(ReportsController))]
    public void AdminOnlyControllers_RequireAdminForReading(Type controller)
    {
        var authorize = controller.GetCustomAttribute<AuthorizeAttribute>(inherit: false);

        Assert.Equal(AppRoles.Admin, authorize?.Roles);
    }

    // Rezervacije, preporuke i historija aktivnosti su samo za korisnika mobilne aplikacije; administrator ne rezerviše.
    [Fact]
    public void UserOnlyEndpoints_RequireUserRole()
    {
        Assert.Equal(AppRoles.User, typeof(ReservationsController).GetCustomAttribute<AuthorizeAttribute>(inherit: false)?.Roles);
        Assert.Equal(AppRoles.User, typeof(RecommendationsController).GetCustomAttribute<AuthorizeAttribute>(inherit: false)?.Roles);
        Assert.Equal(
            AppRoles.User,
            typeof(UsersController).GetMethod(nameof(UsersController.GetMyActivity))!.GetCustomAttribute<AuthorizeAttribute>()?.Roles);
    }

    [Theory]
    [InlineData(nameof(UsersController.UpdateMe), AppRoles.User)]
    [InlineData(nameof(UsersController.ChangeMyPassword), AppRoles.User)]
    [InlineData(nameof(UsersController.UpdateMyImage), AppRoles.User)]
    [InlineData(nameof(UsersController.GetMyImage), AppRoles.User)]
    [InlineData(nameof(UsersController.GetImage), AppRoles.Admin)]
    public void ProfileEndpoints_RequireRole(string action, string role)
    {
        var authorize = typeof(UsersController).GetMethod(action)!.GetCustomAttribute<AuthorizeAttribute>();

        Assert.Equal(role, authorize?.Roles);
    }
}
