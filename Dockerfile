# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
#
# Multi-Arch: pretix veröffentlicht pretix/standalone nur für amd64.
#   amd64 -> offizielles Image, per Digest festgehalten
#   arm64 -> Nachbau nach dem Upstream-Dockerfile aus demselben pretix-Quellstand
# BuildKit baut nur den Zweig der Zielarchitektur.
# Update des Basis-Stands: PRETIX_VERSION, Digest, Quell-Commit und constraints-arm64.txt gemeinsam ändern.
ARG PRETIX_VERSION=2026.7.6

# ---- amd64 -----------------------------------------------------------------
FROM pretix/standalone:2026.7@sha256:9e50ec33cf1f561549244ef19ecb42c46ef78bc9a06e0640ba1207d3e78d060f AS base-amd64

# ---- arm64 -----------------------------------------------------------------
FROM scratch AS pretix-src
# Flacher Abruf über den Tag, --checksum hält den Commit fest (Abruf über die SHA lädt die ganze Historie).
ADD --checksum=e50c53c294efd5f4d8150f8b7f4df398fe6ac779 https://github.com/pretix/pretix.git#v2026.7.6 /

FROM node:22.23.4-trixie-slim@sha256:be1e2a3dc2c4fd68cdfadad2a696a280e0d2749098bee509230174d72fb768c6 AS node

FROM python:3.13.18-trixie@sha256:0bb0e853c470a5226d6c32322c4acf37db1d13ec430f053b1967fa1b29e8210c AS base-arm64
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential gettext git libffi-dev libjpeg-dev libmemcached-dev libpq-dev libssl-dev \
        libxml2-dev libxslt1-dev locales nginx python3-virtualenv python3-dev sudo supervisor \
        libmaxminddb0 libmaxminddb-dev zlib1g-dev && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx && \
    dpkg-reconfigure locales && \
    locale-gen C.UTF-8 && \
    /usr/sbin/update-locale LANG=C.UTF-8 && \
    mkdir /etc/pretix /data /static /etc/supervisord && \
    useradd -ms /bin/bash -d /pretix -u 15371 pretixuser && \
    chmod 0755 /pretix && \
    echo 'pretixuser ALL=(ALL) NOPASSWD:SETENV: /usr/bin/supervisord' >> /etc/sudoers

ENV LC_ALL=C.UTF-8 \
    DJANGO_SETTINGS_MODULE=production_settings

COPY --from=pretix-src deployment/docker/pretix.bash /usr/local/bin/pretix
COPY --from=pretix-src deployment/docker/supervisord /etc/supervisord
COPY --from=pretix-src deployment/docker/supervisord.all.conf /etc/supervisord.all.conf
COPY --from=pretix-src deployment/docker/supervisord.web.conf /etc/supervisord.web.conf
COPY --from=pretix-src deployment/docker/nginx.conf /etc/nginx/nginx.conf
COPY --from=pretix-src deployment/docker/nginx-max-body-size.conf /etc/nginx/conf.d/nginx-max-body-size.conf
COPY --from=pretix-src deployment/docker/production_settings.py /pretix/src/production_settings.py
COPY --from=pretix-src pyproject.toml /pretix/pyproject.toml
COPY --from=pretix-src _build /pretix/_build
COPY --from=pretix-src src /pretix/src
COPY --from=pretix-src package.json package-lock.json tsconfig.json vite.config.ts /pretix/

COPY constraints-arm64.txt /tmp/constraints.txt
RUN pip3 install --no-cache-dir -U pip==26.3 setuptools==84.2.1 && \
    cd /pretix && \
    PRETIX_DOCKER_BUILD=TRUE pip3 install --no-cache-dir -c /tmp/constraints.txt \
        -e ".[memcached]" gunicorn django-extensions ipython && \
    rm /tmp/constraints.txt

RUN chmod +x /usr/local/bin/pretix && \
    rm /etc/nginx/sites-enabled/default && \
    cd /pretix/src && \
    rm -f pretix.cfg && \
    mkdir -p data && \
    chown -R pretixuser:pretixuser /pretix /data data && \
    sudo -u pretixuser make production

USER pretixuser
VOLUME ["/etc/pretix", "/data"]
EXPOSE 80
ENTRYPOINT ["pretix"]
CMD ["all"]

# ---- gemeinsame Schicht ----------------------------------------------------
FROM base-${TARGETARCH}

USER root

# upgrade: offene Debian-Fixes schließen, die dem Basis-Image fehlen (docs/entscheidungen.md).
# --force-confold behält die Konfigurationsdateien von pretix (nginx.conf, sudoers).
RUN export DEBIAN_FRONTEND=noninteractive && \
    apt-get update && \
    apt-get upgrade -y --no-install-recommends -o Dpkg::Options::=--force-confold && \
    apt-get install -y --no-install-recommends ghostscript && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

COPY requirements.txt /build/requirements.txt
COPY ./pretix_custom_fonts /build/pretix-custom-fonts

RUN pip3 install --no-cache-dir --no-build-isolation -r /build/requirements.txt /build/pretix-custom-fonts

USER pretixuser

RUN cd /pretix && python3 -m pretix rebuild
