FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY global.json Directory.Build.props .editorconfig ./
COPY SportReserve.Model/SportReserve.Model.csproj SportReserve.Model/
COPY SportReserve.Services/SportReserve.Services.csproj SportReserve.Services/
COPY SportReserve.Worker/SportReserve.Worker.csproj SportReserve.Worker/
RUN dotnet restore SportReserve.Worker/SportReserve.Worker.csproj

COPY . .
RUN dotnet publish SportReserve.Worker/SportReserve.Worker.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/runtime:10.0
WORKDIR /app
COPY --from=build /app .
USER $APP_UID
ENTRYPOINT ["dotnet", "SportReserve.Worker.dll"]
