# syntax=docker/dockerfile:1
ARG GO_SERIES=1.26
FROM golang:${GO_SERIES}-trixie AS toolchain

FROM debian:13 AS build
COPY --from=toolchain /usr/local/go /usr/local/go
ENV PATH=/usr/local/go/bin:$PATH CGO_ENABLED=0 GOTOOLCHAIN=local
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates debhelper \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY upstream/ .
ARG VERSION
RUN set -eu; \
    install -d /build/debian/lego/usr/bin; \
    go build -p 2 -mod=readonly -trimpath -buildvcs=false \
      -tags 'urfave_cli_no_template grpcnotrace validator_novalidatefn ozzo_validation_no_template' \
      -ldflags "-s -w -X main.version=$VERSION" -o /build/debian/lego/usr/bin/lego .; \
    go clean -cache -modcache

WORKDIR /build
COPY debian/ debian/
ARG REVISION
ARG SOURCE_DATE_EPOCH
RUN set -eu; \
    install -Dm644 /src/LICENSE debian/lego/usr/share/doc/lego/copyright; \
    printf 'lego (%s-%s) trixie; urgency=medium\n\n  * Package upstream %s.\n\n -- lego-deb maintainers <noreply@github.com>  %s\n' \
      "${VERSION#v}" "$REVISION" "$VERSION" "$(date -uR -d "@$SOURCE_DATE_EPOCH")" > debian/changelog; \
    dh_installsystemd --name=lego-renew lego-renew.timer; \
    dh_installdeb; \
    dh_gencontrol; \
    mkdir /out; \
    find debian/lego -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +; \
    dpkg-deb --root-owner-group --build debian/lego /out/

FROM debian:13 AS verify
ARG VERSION
ARG REVISION
COPY --from=build /out/ /out/
RUN set -eu; \
    set -- /out/*.deb; \
    test "$(dpkg-deb -f "$1" Architecture)" = "$(dpkg --print-architecture)"; \
    test "$(dpkg-deb -f "$1" Version)" = "${VERSION#v}-$REVISION"; \
    apt-get update && apt-get install -y --no-install-recommends systemd "$1"; \
    systemd-analyze verify lego-renew.service lego-renew.timer; \
    systemctl is-enabled lego-renew.timer; \
    systemctl disable lego-renew.timer; \
    dpkg -i "$1"; \
    test "$(systemctl is-enabled lego-renew.timer)" = disabled; \
    lego --version | grep -F "$VERSION "; \
    lego dnshelp --code cloudflare | grep -i cloudflare

FROM scratch AS package
COPY --from=verify /out/ /
