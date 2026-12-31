using System.Globalization;
using System.Security.Claims;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;
using SportReserve.API.Middleware;
using SportReserve.Model.Responses;
using SportReserve.Services.Configuration;
using SportReserve.Services.Security;
using SportReserve.Services.Services;

namespace SportReserve.API.Security;

public static class AuthenticationRegistration
{
    public const string UnauthorizedMessage = "Prijava je istekla ili nije ispravna. Prijavite se ponovo.";
    public const string ForbiddenMessage = "Nemate pravo na ovu radnju.";

    public static IServiceCollection AddJwtAuthentication(this IServiceCollection services)
    {
        services.AddHttpContextAccessor();
        services.AddScoped<ICurrentUserService, CurrentUserService>();
        services.AddSingleton<ITokenService, JwtTokenService>();

        services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer();
        services.AddOptions<JwtBearerOptions>(JwtBearerDefaults.AuthenticationScheme)
            .Configure<IOptions<JwtOptions>>((bearer, jwt) =>
            {
                // Claimovi zadržavaju imena iz tokena (sub, role) umjesto dugih .NET naziva.
                bearer.MapInboundClaims = false;
                bearer.TokenValidationParameters = new TokenValidationParameters
                {
                    ValidIssuer = jwt.Value.Issuer,
                    ValidAudience = jwt.Value.Audience,
                    IssuerSigningKey = jwt.Value.CreateSigningKey(),
                    ValidAlgorithms = [SecurityAlgorithms.HmacSha256],
                    ClockSkew = TimeSpan.Zero,
                    NameClaimType = JwtRegisteredClaimNames.Sub,
                    RoleClaimType = JwtTokenService.RoleClaim,
                };
                bearer.Events = new JwtBearerEvents
                {
                    OnTokenValidated = RejectInvalidSessionAsync,
                    OnChallenge = context =>
                    {
                        context.HandleResponse();
                        return WriteErrorAsync(context.HttpContext, StatusCodes.Status401Unauthorized, UnauthorizedMessage);
                    },
                    OnForbidden = context =>
                        WriteErrorAsync(context.HttpContext, StatusCodes.Status403Forbidden, ForbiddenMessage),
                };
            });
        services.AddAuthorization();

        return services;
    }

    private static async Task RejectInvalidSessionAsync(TokenValidatedContext context)
    {
        var principal = context.Principal;
        if (!Guid.TryParse(principal?.FindFirstValue(JwtRegisteredClaimNames.Jti), out var tokenId)
            || !int.TryParse(principal?.FindFirstValue(JwtRegisteredClaimNames.Sub), NumberStyles.None, CultureInfo.InvariantCulture, out var userId))
        {
            context.Fail("Token nema ispravan jti ili sub.");
            return;
        }

        var sessions = context.HttpContext.RequestServices.GetRequiredService<ITokenSessionService>();
        if (!await sessions.IsValidAsync(tokenId, userId, context.HttpContext.RequestAborted))
        {
            context.Fail("Token je opozvan ili korisnik nije aktivan.");
        }
    }

    private static Task WriteErrorAsync(HttpContext context, int statusCode, string message)
    {
        context.Response.StatusCode = statusCode;
        context.Response.Headers[ExceptionMiddleware.CorrelationIdHeader] = context.TraceIdentifier;
        return context.Response.WriteAsJsonAsync(new ErrorResponse(message));
    }
}
