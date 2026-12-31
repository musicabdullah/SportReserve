namespace SportReserve.Model.Exceptions;

public class ValidationException(string message, IReadOnlyDictionary<string, string[]> errors) : Exception(message)
{
    public const string DefaultMessage = "Poslani podaci nisu ispravni.";

    public IReadOnlyDictionary<string, string[]> Errors { get; } = errors;
}
