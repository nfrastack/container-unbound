# SPDX-FileCopyrightText: © 2026 Nfrastack <code@nfrastack.com>
#
# SPDX-License-Identifier: MIT

ARG \
    BASE_IMAGE

FROM ${BASE_IMAGE}

LABEL \
        org.opencontainers.image.title="Unbound" \
        org.opencontainers.image.description="Caching Domain Name Resolver" \
        org.opencontainers.image.url="https://hub.docker.com/r/nfrastack/unbound" \
        org.opencontainers.image.documentation="https://github.com/nfrastack/container-unbound/blob/main/README.md" \
        org.opencontainers.image.source="https://github.com/nfrastack/container-unbound.git" \
        org.opencontainers.image.authors="Nfrastack <code@nfrastack.com>" \
        org.opencontainers.image.vendor="Nfrastack <https://www.nfrastack.com>" \
        org.opencontainers.image.licenses="MIT"

ARG \
    UNBOUND_VERSION="release-1.26.3" \
    UNBOUND_REPO_URL="https://github.com/NLnetLabs/unbound" \
    UNBOUND_UID="5353" \
    UNBOUND_GID="5353" \
    GIT_SHA


COPY CHANGELOG.md /usr/src/container/CHANGELOG.md
COPY LICENSE /usr/src/container/LICENSE
COPY README.md /usr/src/container/README.md

ENV \
    IMAGE_NAME="nfrastack/unbound" \
    IMAGE_REPO_URL="https://github.com/nfrastack/container-unbound/"

RUN echo "" && \
    set -a && \
    eval "$(nfx info)" && \
    BUILD_ENV=" \
                container/CONTAINER_ENABLE_SCHEDULING=TRUE \
                container/CONTAINER_ENABLE_LOGROTATE=TRUE \
                10-unbound/CONTAINER_USER_UNBOUND=${UNBOUND_UID} \
                10-unbound/CONTAINER_GROUP_UNBOUND=${UNBOUND_GID} \
            " && \
    nfx build log image && \
    UNBOUND_BUILD_DEPS_ALPINE=" \
                                bison \
                                build-base \
                                expat-dev \
                                flex \
                                grep \
                                hiredis-dev \
                                libevent-dev \
                                libmnl-dev \
                                libsodium-dev \
                                linux-headers \
                                nghttp2-dev \
                                openssl-dev \
                                protobuf-c-dev \
                                swig \
                               " \
                               && \
    UNBOUND_RUN_DEPS_ALPINE=" \
                                bind-tools \
                                ldns-tools \
                                dnssec-root \
                                expat \
                                hiredis \
                                libevent \
                                libmnl \
                                libsodium \
                                nghttp2 \
                                openssl \
                                protobuf-c \
                            " \
                            && \
    \
    nfx build log image && \
    nfx user add --uid "${UNBOUND_UID}" --gid "${UNBOUND_GID}" --group unbound --home /var/lib/unbound --shell /sbin/nologin unbound && \
    nfx package update && \
    nfx package upgrade && \
    nfx package install \
                        UNBOUND_BUILD_DEPS \
                        UNBOUND_RUN_DEPS \
                        && \
    nfx build repo clone "${UNBOUND_REPO_URL}" "${UNBOUND_VERSION}" /usr/src/unbound && \
    cd /usr/src/unbound && \
    CFLAGS="$CFLAGS -flto=auto" && \
    LDFLAGS="-lssl -lcrypto" && \
    ./configure \
                --build="$CBUILD" \
                --host="$CHOST" \
                --prefix=/usr \
                --sysconfdir=/etc \
                --mandir=/usr/share/man \
                --localstatedir=/var \
                --with-username="" \
                --with-run-dir="" \
                --with-pidfile="" \
                --with-rootkey-file=/usr/share/dnssec-root/trusted-key.key \
                --with-libevent \
                --with-pthreads \
                --enable-relro-now \
                --disable-dsa \
                --disable-gost \
                --disable-rpath \
                --disable-static \
                --enable-cachedb \
                --enable-dnscrypt \
                --enable-dnstap \
                --enable-ipset \
                --enable-pie \
                --with-dynlibmodule \
                --with-libhiredis \
                --with-libnghttps2 \
                --with-libprotobuf-c \
                --with-ssl \
                && \
    \
    sed -i -e '/^LIBS=/s/-lpython.*[[:space:]]/ /' Makefile && \
    make -j$(getconf _NPROCESSORS_ONLN) && \
    make install && \
    strip /usr/sbin/unbound && \
    cd / && \
    nfx build log add "Unbound" "${UNBOUND_VERSION}" "${UNBOUND_REPO_URL}" && \
    nfx package install libcap && \
    setcap cap_net_bind_service+ep /usr/sbin/unbound && \
    nfx package remove libcap && \
    \
    nfx file create-folder --owner unbound:unbound /container/data/unbound && \
    nfx fetch -o /container/data/unbound/named.cache https://www.internic.net/domain/named.cache && \
    chmod 644 /container/data/unbound/named.cache && \
    mv /etc/unbound/unbound.conf /container/data/unbound/unbound.conf && \
    chown -R unbound:unbound /container/data/unbound && \
    \
    nfx package remove \
                    UNBOUND_BUILD_DEPS \
                    && \
    nfx package cleanup && \
    nfx build sbom snapshot

COPY rootfs /
# rebuild verify recipients flow
