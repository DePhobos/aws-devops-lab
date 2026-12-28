# Multi-stage build of podinfo from upstream source (Apache-2.0)
# https://github.com/stefanprodan/podinfo
ARG PODINFO_VERSION=7.0.0
ARG PODINFO_COMMIT=8f30e3ad3bf6e7b49dff35cf5e00bc0fa83233a0

FROM golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS builder
ARG PODINFO_COMMIT
WORKDIR /src
ADD https://github.com/stefanprodan/podinfo.git#${PODINFO_COMMIT} .
RUN go mod download
# Patch a vulnerable dependency of the upstream release (CVE-2026-97044)
RUN go get golang.org/x/net@v0.64.0
RUN CGO_ENABLED=0 go build -trimpath \
    -ldflags "-s -w -X github.com/stefanprodan/podinfo/pkg/version.REVISION=${PODINFO_COMMIT}" \
    -o /out/podinfo ./cmd/podinfo

FROM alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
ARG PODINFO_VERSION
LABEL org.opencontainers.image.version="${PODINFO_VERSION}"
RUN apk upgrade --no-cache \
    && apk add --no-cache ca-certificates \
    && adduser -D -H -u 10001 app
COPY --from=builder /out/podinfo /usr/local/bin/podinfo
COPY --from=builder /src/LICENSE /usr/share/licenses/podinfo/LICENSE
USER 10001
EXPOSE 9898
ENTRYPOINT ["podinfo"]
