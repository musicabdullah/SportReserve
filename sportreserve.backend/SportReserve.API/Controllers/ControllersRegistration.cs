using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Responses;

namespace SportReserve.API.Controllers;

public static class ControllersRegistration
{
    public const string InvalidValueMessage = "Vrijednost nije ispravna.";

    private const string JsonPathPrefix = "$.";

    public static IServiceCollection AddApiControllers(this IServiceCollection services)
    {
        services.AddControllers()
            .AddJsonOptions(options => options.JsonSerializerOptions.Converters.Add(
                new JsonStringEnumConverter(allowIntegerValues: false)))
            .ConfigureApiBehaviorOptions(options =>
                options.InvalidModelStateResponseFactory = context =>
                    new BadRequestObjectResult(new ErrorResponse(ValidationException.DefaultMessage, GetFieldErrors(context.ModelState))));

        return services;
    }

    private static Dictionary<string, string[]>? GetFieldErrors(ModelStateDictionary modelState)
    {
        var invalid = modelState.Where(entry => entry.Value is { Errors.Count: > 0 }).ToList();

        // Tijelo koje se ne može pročitati kao JSON ima ključ "" ili putanju "$...", uz engleski tekst s internim
        // nazivima tipova. Klijent dobija samo polje, ako je poznato.
        if (invalid.Any(entry => entry.Key.Length == 0 || entry.Key.StartsWith('$')))
        {
            var fields = invalid
                .Where(entry => entry.Key.StartsWith(JsonPathPrefix, StringComparison.Ordinal))
                .ToDictionary(entry => ToCamelCase(entry.Key[JsonPathPrefix.Length..]), _ => new[] { InvalidValueMessage });
            return fields.Count > 0 ? fields : null;
        }

        return invalid.ToDictionary(
            entry => ToCamelCase(entry.Key),
            entry => entry.Value!.Errors.Select(error => error.ErrorMessage).ToArray());
    }

    private static string ToCamelCase(string key) => JsonNamingPolicy.CamelCase.ConvertName(key);
}
