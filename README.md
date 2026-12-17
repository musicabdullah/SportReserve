# SportReserve

SportReserve is a system for managing and booking sports facility time slots. Users find a facility in the mobile app, see free slots and book them, while administrators manage facilities, courts, schedules, blocks, reservations, users and reference data in the desktop app and generate PDF reports.

## Getting started

Full setup with Docker will be added together with the Docker services. Until then, the backend can be built and run locally.

### Configuration

All configuration comes from environment variables. Create a local `.env` file in the repository root once:

```bash
cp .env.example .env
```

The development values in `.env.example` work without changes. In the `Development` environment the API and the Worker load `.env` automatically; variables that are already set in the environment take precedence. If a required variable is missing or invalid, the service logs every such variable by name and exits with code 1.

### Backend

Requires the .NET 10 SDK (pinned in `sportreserve.backend/global.json`).

```bash
cd sportreserve.backend
dotnet tool restore
dotnet build SportReserve.slnx -warnaserror
dotnet test SportReserve.slnx
dotnet run --project SportReserve.API      # http://localhost:5080, Swagger at /swagger (Development only)
dotnet run --project SportReserve.Worker
```

## Credentials

Test credentials will be listed here once authentication is implemented.
