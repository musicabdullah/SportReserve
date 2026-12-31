using MapsterMapper;
using Microsoft.Extensions.DependencyInjection;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Availability;
using SportReserve.Services.Recommendations;

namespace SportReserve.Services.Services;

public static class ServicesRegistration
{
    public static IServiceCollection AddSportReserveServices(this IServiceCollection services) =>
        services
            .AddMemoryCache()
            .AddSingleton<ReferenceDataCache>()
            .AddSingleton(MappingConfig.Create())
            .AddSingleton<IMapper, Mapper>()
            .AddScoped<IAuthService, AuthService>()
            .AddScoped<IPasswordResetService, PasswordResetService>()
            .AddScoped<IUserService, UserService>()
            .AddScoped<IAdminUserService, AdminUserService>()
            .AddScoped<ITokenSessionService, TokenSessionService>()
            .AddReferenceServices()
            .AddFacilityServices()
            .AddReservationServices();

    private static IServiceCollection AddFacilityServices(this IServiceCollection services) =>
        services
            .AddScoped<ICRUDService<FacilityResponse, FacilitySearchObject, FacilityRequest, FacilityRequest>, FacilityService>()
            .AddScoped<ICRUDService<CourtResponse, CourtSearchObject, CourtInsertRequest, CourtUpdateRequest>, CourtService>()
            .AddScoped<ICRUDService<CourtScheduleResponse, CourtScheduleSearchObject, CourtScheduleRequest, CourtScheduleRequest>,
                CourtScheduleService>()
            .AddScoped<ICRUDService<CourtBlockResponse, CourtBlockSearchObject, CourtBlockRequest, CourtBlockRequest>, CourtBlockService>()
            .AddScoped<IPublicFacilityService, PublicFacilityService>()
            .AddScoped<IAvailabilityService, AvailabilityService>()
            .AddScoped<IRecommendationService, RecommendationService>();

    private static IServiceCollection AddReservationServices(this IServiceCollection services) =>
        services
            .AddScoped<IReservationService, ReservationService>()
            .AddScoped<IAdminReservationService, AdminReservationService>()
            .AddScoped<IDashboardService, DashboardService>()
            .AddScoped<IReportService, ReportService>();

    private static IServiceCollection AddReferenceServices(this IServiceCollection services) =>
        services
            .AddScoped<ICRUDService<CityResponse, ReferenceSearchObject, CityRequest, CityRequest>, CityService>()
            .AddScoped<ICRUDService<SportResponse, ReferenceSearchObject, SportRequest, SportRequest>, SportService>()
            .AddScoped<ICRUDService<ReservationStatusResponse, ReferenceSearchObject, ReservationStatusRequest, ReservationStatusRequest>,
                ReservationStatusService>()
            .AddScoped<ICRUDService<RoleResponse, ReferenceSearchObject, ReferenceRequest, ReferenceRequest>, RoleService>()
            .AddScoped<SurfaceTypeService>()
            .AddScoped<CourtTypeService>()
            .AddScoped<CancellationReasonService>()
            .AddScoped<BlockReasonService>();
}
