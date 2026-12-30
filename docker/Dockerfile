# Tinydroid in a container, for Android smoke tests in CI and on a host.
#
# Tinydroid enforces one device per computer by locking the host's
# /dev/full node. A container therefore needs that exact node bind-mounted
# from a real host (where /dev is devtmpfs):
#
#   docker run --rm -v /dev/full:/dev/full -v "$PWD:/work" tinydroid:0.11.5 \
#     smoke /work/app-debug.apk /work/out
#
# Without the bind mount Tinydroid exits with code 3 by design. Ordinary
# CI containers and Docker-in-Docker do not satisfy the check unless the
# runner passes the host node through (see README.md).

ARG TINYDROID_VERSION=0.11.5
ARG TINYDROID_SHA256=ea4dda0ab312f455ba64d6c276074c3736fa8a7643086c8d2b88c5ec30207730

FROM debian:trixie-slim AS fetch
ARG TINYDROID_VERSION
ARG TINYDROID_SHA256
# Override only when the build host sits behind a TLS-intercepting proxy:
#   -v /etc/ssl/certs/ca-certificates.crt:/tmp/host-ca.crt:ro \
#   --build-arg CA_BUNDLE=/tmp/host-ca.crt
ARG CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
 && rm -rf /var/lib/apt/lists/*
RUN curl --cacert "$CA_BUNDLE" -fsSL -o /tmp/tinydroid.tar.xz \
      "https://github.com/zhinea/tinydroid/releases/download/v${TINYDROID_VERSION}/tinydroid-v${TINYDROID_VERSION}-linux-x86_64.tar.xz" \
 && echo "${TINYDROID_SHA256}  /tmp/tinydroid.tar.xz" | sha256sum -c - \
 && mkdir -p /opt/tinydroid \
 && tar -xJf /tmp/tinydroid.tar.xz -C /opt/tinydroid --strip-components=1 \
 && rm /tmp/tinydroid.tar.xz

FROM debian:trixie-slim
ARG TINYDROID_VERSION
# WITH_CHROMIUM=1 (default) adds Chromium for WebView pages inside apps
# plus Noto fonts. WITH_CHROMIUM=0 makes a much smaller image; WebView
# then falls back to an "open outside" button.
ARG WITH_CHROMIUM=1
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      adb ca-certificates fonts-dejavu-core tzdata \
 && if [ "$WITH_CHROMIUM" = "1" ]; then \
      apt-get install -y --no-install-recommends \
        chromium fonts-noto-core fonts-noto-color-emoji; \
    fi \
 && rm -rf /var/lib/apt/lists/*

COPY --from=fetch /opt/tinydroid /opt/tinydroid
COPY entrypoint.sh /usr/local/bin/tinydroid-entrypoint
RUN chmod +x /usr/local/bin/tinydroid-entrypoint \
 && mkdir -p /data /work \
 && /opt/tinydroid/tinydroid --help >/dev/null

ENV TINYDROID_HOME=/opt/tinydroid \
    TINYDROID_DATA=/data \
    HOME=/data \
    TZ=Asia/Jakarta

LABEL org.opencontainers.image.title="tinydroid" \
      org.opencontainers.image.version="${TINYDROID_VERSION}" \
      org.opencontainers.image.source="https://github.com/zhinea/tinydroid" \
      org.opencontainers.image.description="Tinydroid Android 11 runtime for debug-APK smoke tests; needs host /dev/full bind mount"

WORKDIR /work
EXPOSE 8080 5555
ENTRYPOINT ["/usr/local/bin/tinydroid-entrypoint"]
CMD ["serve"]
