# SportReserve

SportReserve is a system for managing and booking sports facility time slots. Users find a facility in the mobile app, see free slots and book them, while administrators manage facilities, courts, schedules, blocks, reservations, users and reference data in the desktop app and generate PDF reports.

## Architecture

| Part | Role |
|---|---|
| `SportReserve.API` | REST API with JWT authentication; checks the business rules, writes to the database and publishes messages |
| `SportReserve.Worker` | separate service that sends emails, releases expired holds and completes past reservations |
| `SportReserve.Services`, `SportReserve.Model` | shared by both: business logic and EF Core model; DTOs, requests and messages |
| `sportreserve_mobile`, `sportreserve_desktop` | Flutter apps for users (Android) and administrators (Windows); they only talk to the API |

The API saves a change to SQL Server and then publishes a message to RabbitMQ. The Worker consumes it and sends the email over SMTP. The database diagram is in [docs/erd.mmd](docs/erd.mmd) (Mermaid).

## Getting started

Running the finished system requires only Docker Desktop (Compose v2), an Android emulator and Windows. The .NET and Flutter SDKs are needed only for development.

### 1. Configuration

The configuration is in `.env-tajne.zip` in the repository root. The archive is password protected, and the password was submitted on DLWMS. Extract it directly into the repository root, so that `.env` is next to `docker-compose.yml` and not in a subfolder. No value needs to be changed.

### 2. Backend

Ports 5080, 1433, 5672, 15672, 1025 and 8025 must be free; a locally installed SQL Server usually occupies 1433 and has to be stopped first. From the repository root:

```bash
docker compose up -d --build
docker compose ps
```

The first start downloads the images and can take a few minutes. When `sqlserver`, `rabbitmq` and `api` are `healthy` and `mailpit` and `worker` are `running`, the system is ready:

| Service | URL / port | Notes |
|---|---|---|
| API | http://localhost:5080 | Swagger at `/swagger` (Development only) |
| SQL Server | `localhost,1433` | database `230183`, user `sa`, password `SQL_SA_PASSWORD` from `.env` |
| RabbitMQ | `localhost:5672`, UI http://localhost:15672 | user and password `RABBITMQ_USER` / `RABBITMQ_PASSWORD` from `.env`; UI port `RABBITMQ_UI_PORT` |
| Mailpit | SMTP `localhost:1025`, UI http://localhost:8025 | every email the system sends ends up here; UI port `MAILPIT_UI_PORT` |

On startup the API creates the database, applies migrations and, if the database has no users yet, fills it with test data. Both the API and the Worker connect to RabbitMQ and declare the queues, and the Worker then sends the emails requested by the API. The API and the Worker retry for about 50 seconds while the database or the broker is still starting.

If the API or the Worker stops because of an error, Docker starts it again (`restart: unless-stopped`). A lost connection to RabbitMQ is restored automatically. If the Worker stops receiving messages while the connection is still open, for example because the queue was deleted, it logs the reason and exits, and after the restart it declares the queue and listens again.

```bash
docker compose logs -f api worker   # follow the logs
docker compose down                 # stop; the database is kept in the sqlserver-data volume
docker compose down -v              # stop and delete all data for a clean start
```

### 3. Applications

Download `fit-build-YYYY-MM-DD.zip` from the GitHub release and extract it. Both apps are already built with the API address, so the backend from step 2 must be running on the same computer.

- **Mobile (Android emulator):** uninstall an older version of the app if there is one, drag `app-release.apk` onto the running emulator and open the app. It calls the API at `http://10.0.2.2:5080`, the address of the host computer inside the emulator.
- **Desktop (Windows):** open the `Release` folder and run `sportreserve_desktop.exe`. The other files in the folder are part of the app and must stay next to it. It calls the API at `http://localhost:5080`.

Sign in with the accounts from [Credentials](#credentials). The emulator and the computer must use the Sarajevo time zone, as described in [Flutter apps](#flutter-apps).

### Notes

- Test data covers the last 6 months and the next 14 days, counted from the first start. If the database is older than that, `docker compose down -v` followed by `docker compose up -d` creates a fresh one.
- `DB_USER` must stay `sa`: the SQL Server container only creates the SA login, with the password from `SQL_SA_PASSWORD`.
- The connection to SQL Server uses `TrustServerCertificate=True` because the development container has a self-signed certificate.
- The SQL Server image is published for `amd64` only. On Apple Silicon it runs under emulation and starts more slowly.

## Development

### Environment variables

All configuration comes from environment variables. `.env.example` lists all of them. To work without `.env-tajne.zip`, create `.env` from it once:

```bash
cp .env.example .env
```

Then replace the three `change-me` values: `SQL_SA_PASSWORD` (at least 8 characters from three of these groups: uppercase letters, lowercase letters, digits and symbols; otherwise the SQL Server container stops), `JWT_KEY` (at least 32 characters) and `RABBITMQ_PASSWORD`. The other values work as they are. SQL Server takes the password only when its volume is created, so changing it later requires `docker compose down -v`, which deletes the data.

In the `Development` environment the API and the Worker load `.env` automatically; variables that are already set in the environment take precedence. If a required variable is missing or invalid, the service logs every such variable by name and exits with code 1; in Docker it then keeps restarting until `.env` is corrected, so check `docker compose logs api worker`.

Inside Docker the services reach each other by service name, so Compose sets `DB_HOST` and `RABBITMQ_HOST` itself. The Worker in Docker sends email through `DOCKER_SMTP_HOST` and `DOCKER_SMTP_PORT` (Mailpit by default), while `SMTP_HOST` and `SMTP_PORT` apply when the Worker runs outside Docker. `SMTP_PORT` is also the port on which Mailpit is available on the host.

### Backend

Requires the .NET 10 SDK (pinned in `sportreserve.backend/global.json`). The project stays on .NET 10 because it is the long-term support release, so the ASP.NET Core and EF Core packages use the latest 10.0 version instead of 11.0. To run the API and the Worker outside Docker, start only the infrastructure in Docker first; the hosts in `.env.example` point to `localhost`.

```bash
docker compose up -d --wait sqlserver rabbitmq mailpit
cd sportreserve.backend
dotnet tool restore
dotnet build SportReserve.slnx -warnaserror
dotnet test SportReserve.slnx
dotnet run --project SportReserve.API      # http://localhost:5080, Swagger at /swagger (Development only)
dotnet run --project SportReserve.Worker
```

### Flutter apps

Requires Flutter 3.50 (stable). The frontend lives in `sportreserve.frontend/`:

| Package | Purpose |
|---|---|
| `sportreserve_core` | shared API client, theme, formatting and widgets |
| `sportreserve_mobile` | user app (Android) |
| `sportreserve_desktop` | administration app (Windows) |

The apps show times in the time zone of the device, while schedules and emails use the time zone of the facilities (`TIME_ZONE`, `Europe/Sarajevo`). Set the emulator and the Windows computer to that time zone (Sarajevo, UTC+01:00), otherwise the times in the apps differ from the ones in the schedule. A new Android emulator can start in another time zone: Settings → System → Date & time.

The API address is passed only at run or build time with `--dart-define=API_BASE_URL=...`. Without it the apps show a configuration error instead of starting.

On Windows, building the apps requires **Developer Mode** (Settings → System → For developers), because Flutter links plugins with symlinks. The first desktop build also needs an internet connection: the `printing` plugin downloads the PDFium library used for the PDF report preview. The apps keep the session token in the platform secure storage, so a restarted app stays signed in until the token expires or is revoked.

```bash
cd sportreserve.frontend/sportreserve_desktop
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5080

cd sportreserve.frontend/sportreserve_mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080   # Android emulator; 10.0.2.2 is the host machine
```

Checks, in each of the three packages:

```bash
flutter pub get && flutter analyze && flutter test
```

### Continuous integration

Every pull request to `development` or `main` runs `.github/workflows/ci.yml` on GitHub Actions. The `backend` job runs the backend build and tests above, and the `flutter` job runs the Flutter checks above for all three packages (Flutter 3.50.3). Both checks must pass before a pull request can be merged.

## Authentication

`POST /auth/login` and `POST /auth/register` return a JWT that is sent with every other request as `Authorization: Bearer <token>`. In Swagger, paste the token into the **Authorize** dialog. Login also takes the client application (`Mobile` or `Desktop`): administrators can only use the desktop app and users only the mobile app. `POST /auth/logout` revokes the token on the server, so it stops working immediately even though it has not expired.

Every endpoint requires a valid token except these:

| Endpoint | Why it is anonymous |
|---|---|
| `POST /auth/login` | the user does not have a token yet; this is where it is issued |
| `POST /auth/register` | creates the account; the role is always `Korisnik` and cannot be sent by the client |
| `POST /auth/forgot-password` | the user cannot sign in without the password; the response is the same whether or not the account exists |
| `POST /auth/reset-password` | same flow; the six-digit code from the email replaces the token (valid for 15 minutes, at most 5 wrong attempts) |

## Reservations

A reservation goes through `Pending → Confirmed → Cancelled / Completed`, and every change of status goes through one place, `ReservationStateMachine`, which also writes the status history.

- **Pending.** Tapping "Continue" on a free slot calls `POST /reservations` and holds the slot for 10 minutes (`RESERVATION_HOLD_MINUTES`), or until the slot starts if that is sooner, so nobody else can take it while the user reads the summary. A user has at most one pending reservation: choosing another slot cancels the previous one.
- **Confirmed.** `POST /reservations/{id}/confirm` before the hold expires. After that the API answers 409 and the Worker releases the slot.
- **Cancelled.** The user cancels a pending reservation at any time and a confirmed one at least 2 hours before it starts. An administrator cancels any upcoming confirmed reservation and must give a reason. Confirming and cancelling a confirmed reservation send an email through the Worker.
- **Completed.** Set by the Worker when the slot has passed. An administrator can then give it an additional status, such as "Nije se pojavio".

The project proposal (§4.2.5) described booking as an immediate confirmation. The guidelines (§7) require the `Pending` state for every reservation system, so the hold step is the one intended difference: the screens stay as in the mockups, and a reservation that was never confirmed does not appear in the user's reservations, the activity history or the reports.

Deactivating a user in the desktop app cancels all their upcoming reservations in the same transaction, with the reason "Deaktivacija korisničkog računa", and sends one email. Their token stops working immediately. Activating the account again restores access but not the cancelled reservations.

Double booking is not possible: the slot is checked inside a transaction that first locks the court, and a filtered unique index on active reservations (`HoldsSlot`) rejects a second one. A conflict returns 409. A user can have at most 3 upcoming reservations, up to 30 days ahead.

## Recommendations

The home screen of the mobile app shows "Preporučeno za tebe": up to five facilities, each with one or two reasons. `GET /recommendations` (role `Korisnik`) scores every active facility by the sports, cities and prices of the user's reservations, the facilities they recently viewed and overall popularity, and lowers the score of facilities they already use often. Registration does not ask for a city, so a new user first gets the most popular facilities. Once they add a city to their profile, the facilities in that city come first, ordered by popularity, and then popular ones elsewhere. The signals, weights and a worked example are in [docs/recommender-dokumentacija.md](docs/recommender-dokumentacija.md) (in Bosnian).

## Credentials

| Application | Username | Password | Role |
|---|---|---|---|
| Desktop | `desktop` | `test` | Administrator |
| Mobile | `mobile` | `test` | User (`Korisnik`) |

The accounts are created together with the test data on the first start. `mobile` has a long reservation history and two upcoming reservations, so one more can be booked before the limit of three is reached. All other test users, for example `haris.begic`, also have the password `test`; `dino.karic` and `jelena.savic` are deactivated accounts.

The email of every test user is `<username>@example.com`, for example `mobile@example.com`. Emails are not sent to the internet: open Mailpit at http://localhost:8025 to read them, including the code for a password reset.
