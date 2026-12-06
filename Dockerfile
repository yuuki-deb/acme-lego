# syntax=docker/dockerfile:1
ARG GO_SERIES=1.26
FROM golang:${GO_SERIES}-trixie AS toolchain

FROM debian:13 AS build
COPY --from=toolchain /usr/local/go /usr/local/go
ENV PATH=/usr/local/go/bin:$PATH CGO_ENABLED=0 GOTOOLCHAIN=local
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY upstream/ .
ARG VERSION
ARG REVISION
ARG SOURCE_DATE_EPOCH
RUN set -eu; \
    install -d /pkg/usr/bin; \
    go build -p 2 -mod=readonly -trimpath -buildvcs=false \
      -tags 'urfave_cli_no_template grpcnotrace validator_novalidatefn ozzo_validation_no_template' \
      -ldflags "-s -w -X main.version=$VERSION" -o /pkg/usr/bin/lego .; \
    go clean -cache -modcache; \
    arch=$(dpkg --print-architecture); \
    install -d /pkg/DEBIAN /pkg/usr/share/doc/lego /out; \
    install -m 644 LICENSE /pkg/usr/share/doc/lego/copyright; \
    printf '%s\n' 'Package: lego' "Version: ${VERSION#v}-$REVISION" \
      "Architecture: $arch" 'Maintainer: lego-deb maintainers <noreply@github.com>' \
      'Section: net' 'Priority: optional' 'Depends: ca-certificates' \
      'Homepage: https://github.com/go-acme/lego' \
      'Description: ACME client with upstream DNS providers' > /pkg/DEBIAN/control; \
    find /pkg -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +; \
    dpkg-deb --root-owner-group --build /pkg /out/

FROM debian:13 AS verify
ARG VERSION
ARG REVISION
COPY --from=build /out/ /out/
RUN set -eu; \
    set -- /out/*.deb; \
    test "$(dpkg-deb -f "$1" Architecture)" = "$(dpkg --print-architecture)"; \
    test "$(dpkg-deb -f "$1" Version)" = "${VERSION#v}-$REVISION"; \
    apt-get update && apt-get install -y --no-install-recommends "$1"; \
    lego --version | grep -F "$VERSION "; \
    lego dnshelp --code cloudflare | grep -i cloudflare

FROM scratch AS package
COPY --from=verify /out/ /
