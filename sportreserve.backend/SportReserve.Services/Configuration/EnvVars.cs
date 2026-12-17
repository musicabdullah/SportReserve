namespace SportReserve.Services.Configuration;

public static class EnvVars
{
    public const string AspNetCoreEnvironment = "ASPNETCORE_ENVIRONMENT";
    public const string DotNetEnvironment = "DOTNET_ENVIRONMENT";

    public const string ApiPort = "API_PORT";

    public const string DbHost = "DB_HOST";
    public const string DbPort = "DB_PORT";
    public const string DbName = "DB_NAME";
    public const string DbUser = "DB_USER";
    public const string SqlSaPassword = "SQL_SA_PASSWORD";

    public const string JwtKey = "JWT_KEY";
    public const string JwtIssuer = "JWT_ISSUER";
    public const string JwtAudience = "JWT_AUDIENCE";
    public const string JwtExpiresMinutes = "JWT_EXPIRES_MINUTES";

    public const string RabbitMqHost = "RABBITMQ_HOST";
    public const string RabbitMqPort = "RABBITMQ_PORT";
    public const string RabbitMqUser = "RABBITMQ_USER";
    public const string RabbitMqPassword = "RABBITMQ_PASSWORD";

    public const string SmtpHost = "SMTP_HOST";
    public const string SmtpPort = "SMTP_PORT";
    public const string SmtpUser = "SMTP_USER";
    public const string SmtpPassword = "SMTP_PASSWORD";
    public const string SmtpUseSsl = "SMTP_USE_SSL";
    public const string SmtpFrom = "SMTP_FROM";

    public const string CorsOrigins = "CORS_ORIGINS";

    public const string ReservationHoldMinutes = "RESERVATION_HOLD_MINUTES";
    public const string TimeZone = "TIME_ZONE";

    public const string HoldExpiryIntervalSeconds = "HOLD_EXPIRY_INTERVAL_SECONDS";
    public const string CompletionIntervalMinutes = "COMPLETION_INTERVAL_MINUTES";
}
