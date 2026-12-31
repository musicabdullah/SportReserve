using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.IdentityModel.JsonWebTokens;
using SportReserve.API.Middleware;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;

namespace SportReserve.Tests.Middleware;

public class ExceptionMiddlewareTests
{
    public static TheoryData<Exception, int> KnownExceptions => new()
    {
        { new BusinessException("Objekat nije aktivan."), StatusCodes.Status400BadRequest },
        { new ForbiddenException("Rezervacija nije vaša."), StatusCodes.Status403Forbidden },
        { new NotFoundException("Teren ne postoji."), StatusCodes.Status404NotFound },
        { new ConflictException("Termin je upravo zauzet."), StatusCodes.Status409Conflict },
    };

    [Theory]
    [MemberData(nameof(KnownExceptions))]
    public async Task KnownException_ReturnsMappedStatusAndMessage(Exception exception, int expectedStatus)
    {
        var context = await InvokeThrowing(exception);

        Assert.Equal(expectedStatus, context.Response.StatusCode);
        using var body = await ReadBody(context);
        Assert.Equal(exception.Message, body.RootElement.GetProperty("message").GetString());
        Assert.False(body.RootElement.TryGetProperty("errors", out _));
        Assert.False(body.RootElement.TryGetProperty("reservations", out _));
        AssertErrorHeaders(context);
    }

    [Fact]
    public async Task ReservationConflictException_Returns409WithAffectedReservations()
    {
        var startUtc = new DateTime(2027, 1, 10, 9, 0, 0, DateTimeKind.Utc);
        var exception = new ReservationConflictException(
            "Blokada se preklapa s aktivnim rezervacijama (1).",
            [new AffectedReservationResponse("SR-2027-0001", "Amra Hodžić", startUtc, startUtc.AddHours(1))]);

        var context = await InvokeThrowing(exception);

        Assert.Equal(StatusCodes.Status409Conflict, context.Response.StatusCode);
        using var body = await ReadBody(context);
        Assert.Equal(exception.Message, body.RootElement.GetProperty("message").GetString());
        var reservation = body.RootElement.GetProperty("reservations")[0];
        Assert.Equal("SR-2027-0001", reservation.GetProperty("reservationNumber").GetString());
        Assert.Equal("Amra Hodžić", reservation.GetProperty("userFullName").GetString());
        Assert.Equal(startUtc, reservation.GetProperty("startUtc").GetDateTime().ToUniversalTime());
        Assert.False(body.RootElement.TryGetProperty("errors", out _));
        AssertErrorHeaders(context);
    }

    [Fact]
    public async Task ValidationException_Returns400WithFieldErrors()
    {
        var errors = new Dictionary<string, string[]> { ["price"] = ["Cijena mora biti između 0,00 i 1.000,00 KM."] };

        var context = await InvokeThrowing(new ValidationException("Poslani podaci nisu ispravni.", errors));

        Assert.Equal(StatusCodes.Status400BadRequest, context.Response.StatusCode);
        using var body = await ReadBody(context);
        Assert.Equal("Poslani podaci nisu ispravni.", body.RootElement.GetProperty("message").GetString());
        var priceErrors = body.RootElement.GetProperty("errors").GetProperty("price");
        Assert.Equal("Cijena mora biti između 0,00 i 1.000,00 KM.", priceErrors[0].GetString());
        AssertErrorHeaders(context);
    }

    [Fact]
    public async Task UnknownException_Returns500WithoutInternalDetails()
    {
        var context = await InvokeThrowing(new InvalidOperationException("tajni detalj iz baze"));

        Assert.Equal(StatusCodes.Status500InternalServerError, context.Response.StatusCode);
        var raw = await ReadRawBody(context);
        Assert.DoesNotContain("tajni detalj", raw);
        Assert.DoesNotContain("InvalidOperationException", raw);
        using var body = JsonDocument.Parse(raw);
        Assert.Equal(ExceptionMiddleware.UnexpectedErrorMessage, body.RootElement.GetProperty("message").GetString());
        AssertErrorHeaders(context);
    }

    [Fact]
    public async Task NoException_LeavesResponseUntouched()
    {
        var context = CreateContext();
        var middleware = new ExceptionMiddleware(
            ctx => { ctx.Response.StatusCode = StatusCodes.Status204NoContent; return Task.CompletedTask; },
            NullLogger<ExceptionMiddleware>.Instance);

        await middleware.InvokeAsync(context);

        Assert.Equal(StatusCodes.Status204NoContent, context.Response.StatusCode);
        Assert.False(context.Response.Headers.ContainsKey(ExceptionMiddleware.CorrelationIdHeader));
    }

    [Fact]
    public async Task RequestAbortedByClient_IsNotReportedAsServerError()
    {
        using var aborted = new CancellationTokenSource();
        await aborted.CancelAsync();
        var context = CreateContext();
        context.RequestAborted = aborted.Token;
        var middleware = new ExceptionMiddleware(
            ctx => throw new OperationCanceledException(ctx.RequestAborted),
            NullLogger<ExceptionMiddleware>.Instance);

        await middleware.InvokeAsync(context);

        Assert.Equal(StatusCodes.Status200OK, context.Response.StatusCode);
        Assert.Equal(0, context.Response.Body.Length);
        Assert.False(context.Response.Headers.ContainsKey(ExceptionMiddleware.CorrelationIdHeader));
    }

    [Fact]
    public async Task CancellationWithoutClientAbort_Returns500()
    {
        var context = await InvokeThrowing(new OperationCanceledException());

        Assert.Equal(StatusCodes.Status500InternalServerError, context.Response.StatusCode);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Exception_IsLoggedWithUserAndQueryString(bool isUnexpected)
    {
        var context = CreateContext();
        context.Request.Path = "/reservations";
        context.Request.QueryString = new QueryString("?page=2&statusId=1");
        context.User = new ClaimsPrincipal(new ClaimsIdentity([new Claim(JwtRegisteredClaimNames.Sub, "42")], "test"));

        var entry = await InvokeAndReadLog(context, isUnexpected ? new InvalidOperationException("greška") : new ConflictException("Zauzeto."));

        Assert.Equal(isUnexpected ? LogLevel.Error : LogLevel.Warning, entry.Level);
        Assert.Contains("UserId 42", entry.Message);
        Assert.Contains("/reservations?page=2&statusId=1", entry.Message);
    }

    [Fact]
    public async Task AnonymousRequestWithException_IsLoggedWithoutUser()
    {
        var entry = await InvokeAndReadLog(CreateContext(), new InvalidOperationException("greška"));

        Assert.Contains("UserId (null)", entry.Message);
    }

    private static async Task<(LogLevel Level, string Message)> InvokeAndReadLog(HttpContext context, Exception exception)
    {
        var logger = new ListLogger();
        await new ExceptionMiddleware(_ => throw exception, logger).InvokeAsync(context);
        return Assert.Single(logger.Entries);
    }

    private sealed class ListLogger : ILogger<ExceptionMiddleware>
    {
        public List<(LogLevel Level, string Message)> Entries { get; } = [];

        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;

        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter) =>
            Entries.Add((logLevel, formatter(state, exception)));
    }

    private static DefaultHttpContext CreateContext()
    {
        var context = new DefaultHttpContext { TraceIdentifier = "test-correlation-id" };
        context.Response.Body = new MemoryStream();
        return context;
    }

    private static async Task<DefaultHttpContext> InvokeThrowing(Exception exception)
    {
        var context = CreateContext();
        var middleware = new ExceptionMiddleware(_ => throw exception, NullLogger<ExceptionMiddleware>.Instance);
        await middleware.InvokeAsync(context);
        return context;
    }

    private static async Task<string> ReadRawBody(HttpContext context)
    {
        context.Response.Body.Position = 0;
        using var reader = new StreamReader(context.Response.Body, leaveOpen: true);
        return await reader.ReadToEndAsync();
    }

    private static async Task<JsonDocument> ReadBody(HttpContext context) =>
        JsonDocument.Parse(await ReadRawBody(context));

    private static void AssertErrorHeaders(HttpContext context)
    {
        Assert.StartsWith("application/json", context.Response.ContentType);
        Assert.Equal("test-correlation-id", context.Response.Headers[ExceptionMiddleware.CorrelationIdHeader].ToString());
    }
}
