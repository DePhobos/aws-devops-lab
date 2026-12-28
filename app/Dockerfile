# Multi-stage build of podinfo from upstream source (Apache-2.0)
# https://github.com/stefanprodan/podinfo
ARG PODINFO_VERSION=7.0.0
ARG PODINFO_COMMIT=8f30e3ad3bf6e7b49dff35cf5e00bc0fa83233a0

FROM golang:1.27-alpine AS builder
ARG PODINFO_COMMIT
WORKDIR /src
ADD https://github.com/stefanprodan/podinfo.git#${PODINFO_COMMIT} .
RUN go mod download
# Patch a vulnerable dependency of the upstream release (CVE-2026-97044)
RUN go get golang.org/x/net@v0.64.0
RUN CGO_ENABLED=0 go build -trimpath \
    -ldflags "-s -w -X github.com/stefanprodan/podinfo/pkg/version.REVISION=${PODINFO_COMMIT}" \
    -o /out/podinfo ./cmd/podinfo

FROM alpine:3.24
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
