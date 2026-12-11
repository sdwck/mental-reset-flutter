# Mental Reset API container for Render (also runs locally: docker build -f backend/Dockerfile .)
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY backend/src/MentalReset.Api.csproj ./
RUN dotnet restore
COPY backend/src/ ./
RUN dotnet publish -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /app .
RUN mkdir -p /app/uploads && chown -R $APP_UID /app
USER $APP_UID
# The demo database lives in /tmp: Render's free disk is not persistent anyway.
ENV ConnectionStrings__Db="Data Source=/tmp/mental_reset.db"
# Render passes the port in $PORT (10000 by default).
CMD ["sh", "-c", "ASPNETCORE_URLS=http://0.0.0.0:${PORT:-10000} exec dotnet MentalReset.Api.dll"]
