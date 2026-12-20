namespace SportReserve.Model.Constants;

public static class AccountRules
{
    public const string EmailPattern = @"^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$";
    public const string EmailMessage = "Email mora biti u formatu ime@domena.ba.";

    public const string PasswordPattern = @"^(?=.*\p{L})(?=.*[0-9]).{8,100}$";
    public const string PasswordMessage = "Lozinka mora imati 8 do 100 znakova, bar jedno slovo i bar jedan broj.";
}
