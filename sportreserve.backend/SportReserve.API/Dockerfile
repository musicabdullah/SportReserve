FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY global.json Directory.Build.props .editorconfig ./
COPY SportReserve.Model/SportReserve.Model.csproj SportReserve.Model/
COPY SportReserve.Services/SportReserve.Services.csproj SportReserve.Services/
COPY SportReserve.API/SportReserve.API.csproj SportReserve.API/
RUN dotnet restore SportReserve.API/SportReserve.API.csproj

COPY . .
RUN dotnet publish SportReserve.API/SportReserve.API.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /app .
# Image podrazumijevano sluša na 8080; port dolazi iz API_PORT (Kestrel u Program.cs).
ENV ASPNETCORE_HTTP_PORTS=
USER $APP_UID
ENTRYPOINT ["dotnet", "SportReserve.API.dll"]
