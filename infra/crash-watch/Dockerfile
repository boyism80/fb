ARG GATEWAY_SYMBOLS=ghcr.io/boyism80/fb/gateway-symbols:latest
ARG LOGIN_SYMBOLS=ghcr.io/boyism80/fb/login-symbols:latest
ARG GAME_SYMBOLS=ghcr.io/boyism80/fb/game-symbols:latest

FROM ${GATEWAY_SYMBOLS} AS gateway
FROM ${LOGIN_SYMBOLS} AS login
FROM ${GAME_SYMBOLS} AS game

FROM python:3.12-slim

WORKDIR /app
RUN apt-get update -y && \
    apt-get install -y --no-install-recommends binutils elfutils && \
    rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir kubernetes==32.0.1 docker==7.1.0
COPY --from=gateway /symbols/ /symbols/
COPY --from=login /symbols/ /symbols/
COPY --from=game /symbols/ /symbols/
COPY watch.py /app/watch.py

ENV PYTHONUNBUFFERED=1
CMD ["python", "/app/watch.py"]
