using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;

namespace SportReserve.API.Middleware;

public class ExceptionMiddleware(RequestDelegate next, ILogger<ExceptionMiddleware> logger)
{
    public const string CorrelationIdHeader = "X-Correlation-Id";
    public const string UnexpectedErrorMessage = "Došlo je do neočekivane greške. Pokušajte ponovo.";

    public async Task InvokeAsync(HttpContext context)
    {
        try
        {
            await next(context);
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
            // Klijent je prekinuo zahtjev: nema kome poslati odgovor i nije greška servera.
            logger.LogInformation("Zahtjev prekinut od klijenta. CorrelationId {CorrelationId}, {Method} {Path}",
                context.TraceIdentifier, context.Request.Method, context.Request.Path);
        }
        catch (Exception exception)
        {
            var correlationId = context.TraceIdentifier;

            if (context.Response.HasStarted)
            {
                logger.LogError(exception, "Greška nakon početka odgovora. CorrelationId {CorrelationId}, {Method} {Path}",
                    correlationId, context.Request.Method, context.Request.Path);
                throw;
            }

            var (statusCode, body) = Map(exception);

            if (statusCode == StatusCodes.Status500InternalServerError)
            {
                logger.LogError(exception, "Neobrađena greška. CorrelationId {CorrelationId}, {Method} {Path}",
                    correlationId, context.Request.Method, context.Request.Path);
            }
            else
            {
                logger.LogWarning("{ExceptionType} ({StatusCode}): {Message}. CorrelationId {CorrelationId}, {Method} {Path}",
                    exception.GetType().Name, statusCode, exception.Message, correlationId, context.Request.Method, context.Request.Path);
            }

            context.Response.Clear();
            context.Response.StatusCode = statusCode;
            context.Response.Headers[CorrelationIdHeader] = correlationId;
            await context.Response.WriteAsJsonAsync(body);
        }
    }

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
