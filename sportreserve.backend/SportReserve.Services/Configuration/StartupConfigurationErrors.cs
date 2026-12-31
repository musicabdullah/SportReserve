using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace SportReserve.Services.Configuration;

// Pokreće ValidateOnStart provjere prije starta hosta i vraća sve greške odjednom (prazna lista = konfiguracija ispravna).
// Jedna neispravna Options klasa baca OptionsValidationException, a više njih AggregateException.
public static class StartupConfigurationErrors
{
    public static IReadOnlyList<string> Validate(IServiceProvider services)
    {
        try
        {
            services.GetRequiredService<IStartupValidator>().Validate();
            return [];
        }
        catch (OptionsValidationException single)
        {
            return [.. single.Failures];
        }
        catch (AggregateException many) when (many.InnerExceptions.All(e => e is OptionsValidationException))
        {
            return [.. many.InnerExceptions.Cast<OptionsValidationException>().SelectMany(e => e.Failures)];
        }
    }
}
