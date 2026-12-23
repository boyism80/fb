ARG BUILD_IMAGE=ghcr.io/boyism80/fb/build:latest

FROM --platform=$BUILDPLATFORM ${BUILD_IMAGE} AS build
WORKDIR /app
COPY include ./include
COPY server/bot/src/crew ./server/bot/src/crew
COPY tools/luarun ./tools/luarun
RUN bash tools/luarun/build.sh /luarun

FROM python:3.12-alpine
WORKDIR /app
COPY tools/luarun/scenes.py tools/luarun/measurer.py tools/luarun/luarun.cpp tools/luarun/build.bat ./tools/luarun/
COPY server/bot/src/crew ./server/bot/src/crew
COPY include/fb/bot/crew ./include/fb/bot/crew
COPY --from=build /luarun /luarun
RUN mkdir runners && mv /luarun "runners/$(python -c 'import sys; sys.path.insert(0, "tools/luarun"); from scenes import ROOT, digest; print(digest(ROOT))')"
USER 1654
ENV PYTHONDONTWRITEBYTECODE=1
CMD ["python", "tools/luarun/measurer.py", "--runners", "runners"]
