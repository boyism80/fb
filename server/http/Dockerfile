ARG DATA_IMAGE=ghcr.io/boyism80/fb/data:latest

FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:8.0 AS build
ARG SERVICE
ARG BUILD_TYPE=Release
ENV SERVICE=$SERVICE

WORKDIR /app
COPY server/http ./http
COPY server/${SERVICE} ./${SERVICE}
RUN dotnet publish -c ${BUILD_TYPE} -o /app/dist/${SERVICE} ./${SERVICE}

FROM ${DATA_IMAGE} AS data
ARG SERVICE
RUN mkdir -p /fb/assets/${SERVICE}

FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/aspnet:8.0
ARG SERVICE
ENV SERVICE=$SERVICE
ENV TZ=Asia/Seoul
COPY --from=build /app/dist/${SERVICE} /app
COPY --chown=1654:1654 --from=data /fb/data/json/server/ /app/json/
COPY --from=data /fb/assets/${SERVICE}/ /app/
COPY infra/db/migrations /app/migrations
WORKDIR /app
ENTRYPOINT ["sh", "-c", "exec dotnet ${SERVICE}.dll"]
