using System.Security.Claims;
using Microsoft.IdentityModel.JsonWebTokens;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;

namespace SportReserve.API.Middleware;

public class ExceptionMiddleware(RequestDelegate next, ILogger<ExceptionMiddleware> logger)
{
    public const string CorrelationIdHeader = "X-Correlation-Id";
    public const string UnexpectedErrorMessage = "Došlo je do neočekivane greške. Pokušajte ponovo.";

    private const string RequestInfo = "CorrelationId {CorrelationId}, UserId {UserId}, {Method} {Path}{QueryString}";

    public async Task InvokeAsync(HttpContext context)
    {
        try
        {
            await next(context);
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
            // Klijent je prekinuo zahtjev: nema kome poslati odgovor i nije greška servera.
            logger.LogInformation("Zahtjev prekinut od klijenta. " + RequestInfo,
                context.TraceIdentifier, GetUserId(context), context.Request.Method, context.Request.Path, context.Request.QueryString);
        }
        catch (Exception exception)
        {
            var correlationId = context.TraceIdentifier;

            if (context.Response.HasStarted)
            {
                logger.LogError(exception, "Greška nakon početka odgovora. " + RequestInfo,
                    correlationId, GetUserId(context), context.Request.Method, context.Request.Path, context.Request.QueryString);
                throw;
            }

            var (statusCode, body) = Map(exception);

            if (statusCode == StatusCodes.Status500InternalServerError)
            {
                logger.LogError(exception, "Neobrađena greška. " + RequestInfo,
                    correlationId, GetUserId(context), context.Request.Method, context.Request.Path, context.Request.QueryString);
            }
            else
            {
                logger.LogWarning("{ExceptionType} ({StatusCode}): {Message}. " + RequestInfo,
                    exception.GetType().Name, statusCode, exception.Message,
                    correlationId, GetUserId(context), context.Request.Method, context.Request.Path, context.Request.QueryString);
            }

            context.Response.Clear();
            context.Response.StatusCode = statusCode;
            context.Response.Headers[CorrelationIdHeader] = correlationId;
            await context.Response.WriteAsJsonAsync(body);
        }
    }

    // Prazno za anonimne zahtjeve i neispravan token.
    private static string? GetUserId(HttpContext context) => context.User.FindFirstValue(JwtRegisteredClaimNames.Sub);

    private static (int StatusCode, ErrorResponse Body) Map(Exception exception) => exception switch
    {
        ValidationException e => (StatusCodes.Status400BadRequest, new ErrorResponse(e.Message, e.Errors)),
        BusinessException e => (StatusCodes.Status400BadRequest, new ErrorResponse(e.Message)),
        ForbiddenException e => (StatusCodes.Status403Forbidden, new ErrorResponse(e.Message)),
        NotFoundException e => (StatusCodes.Status404NotFound, new ErrorResponse(e.Message)),
        ReservationConflictException e => (StatusCodes.Status409Conflict, new ErrorResponse(e.Message, Reservations: e.Reservations)),
        ConflictException e => (StatusCodes.Status409Conflict, new ErrorResponse(e.Message)),
        _ => (StatusCodes.Status500InternalServerError, new ErrorResponse(UnexpectedErrorMessage)),
    };
}
