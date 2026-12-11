# syntax=docker/dockerfile:1.7

# ---- build ----
FROM mcr.microsoft.com/dotnet/sdk:8.0-alpine AS build
WORKDIR /src
COPY CatalogApi.csproj ./
RUN dotnet restore
COPY . ./
RUN dotnet publish -c Release -o /out --no-restore

# ---- runtime: small ASP.NET image, non-root ----
FROM mcr.microsoft.com/dotnet/aspnet:8.0-alpine AS runtime
ENV PORT=8080 \
    DOTNET_RUNNING_IN_CONTAINER=true
# Pick up Alpine security fixes (openssl, busybox, ...) released after the base image was built
RUN apk upgrade --no-cache
WORKDIR /app
COPY --from=build /out ./
# numeric UID of the built-in "app" user so runAsNonRoot can verify it
USER 1654:1654
EXPOSE 8080
ENTRYPOINT ["dotnet", "CatalogApi.dll"]
