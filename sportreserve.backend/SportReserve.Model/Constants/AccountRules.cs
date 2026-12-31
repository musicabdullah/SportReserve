namespace SportReserve.Model.Constants;

public static class AccountRules
{
    public const string EmailPattern = @"^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$";
    public const string EmailMessage = "Email mora biti u formatu ime@domena.ba.";

    // Isti format za telefon korisnika i telefon sportskog objekta.
    public const string PhonePattern = @"^\+?[0-9](?: ?[0-9]){7,14}$";
    public const string PhoneMessage = "Telefon mora imati 8 do 15 cifara, npr. 061 123 456 ili +387 61 123 456.";

    public const string PasswordPattern = @"^(?=.*\p{L})(?=.*[0-9]).{8,100}$";
    public const string PasswordMessage = "Lozinka mora imati 8 do 100 znakova, bar jedno slovo i bar jedan broj.";
}
