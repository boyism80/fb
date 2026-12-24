ARG BUILD_IMAGE=ghcr.io/boyism80/fb/build

FROM --platform=$BUILDPLATFORM ${BUILD_IMAGE} AS build

# Build type argument - Release as default for Dockerfile
ARG BUILD_TYPE=Release

WORKDIR /app
COPY tools/fb-cmake-jobs.sh /usr/local/bin/fb-cmake-jobs
RUN chmod +x /usr/local/bin/fb-cmake-jobs

COPY include ./include
COPY server/gateway ./gateway

WORKDIR /app/gateway/build
RUN cmake -DCMAKE_BUILD_TYPE=${BUILD_TYPE} ..
RUN cmake --build . --config ${BUILD_TYPE} --parallel "$(fb-cmake-jobs)"
RUN objcopy --only-keep-debug app app.debug && if [ "${BUILD_TYPE}" = "Release" ]; then strip app; fi

FROM scratch AS symbols
COPY --from=build /app/gateway/build/app.debug /symbols/gateway.debug

FROM --platform=$BUILDPLATFORM ubuntu:24.04
RUN apt-get update -y && \
    apt-get install -y --no-install-recommends binutils gdb libasan8 libncursesw6 libssl3t64 libstdc++6 libubsan1 tzdata && \
    rm -rf /var/lib/apt/lists/*
COPY --from=build /usr/local/lib/*.so.* /usr/local/lib/
RUN ldconfig
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8
ENV TZ=Asia/Seoul
WORKDIR /app
COPY --from=build /app/gateway/build/app ./gateway

WORKDIR /app
CMD ["./gateway"]
