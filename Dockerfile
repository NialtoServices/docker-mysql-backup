# syntax=docker/dockerfile:1
#
# Copyright 2026 Nialto Services Ltd
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

ARG MYSQL_VERSION=latest
ARG RCLONE_VERSION=latest

FROM rclone/rclone:${RCLONE_VERSION} AS rclone

FROM mysql:${MYSQL_VERSION}

ARG TARGETARCH

LABEL org.opencontainers.image.description="Scheduled MySQL backups with rclone"
LABEL org.opencontainers.image.licenses="Apache-2.0"
LABEL org.opencontainers.image.source="https://github.com/NialtoServices/docker-mysql-backup"

# The upstream mysql image ends with USER mysql; we need root to write crontabs and acquire /run/lock/backup.lock.
USER root

RUN \
microdnf install -y --nodocs --setopt=install_weak_deps=0 cronie curl hostname util-linux-core zstd && \
microdnf clean all && \
rm -rf /var/cache/yum

ADD --chmod=0755 https://github.com/krallin/tini/releases/download/v0.19.0/tini-static-${TARGETARCH} /sbin/tini

COPY --from=rclone /usr/local/bin/rclone /usr/local/bin/rclone

COPY ./bin/backup /usr/local/bin/backup
COPY ./bin/notify-failure /usr/local/bin/notify-failure
COPY ./bin/prune /usr/local/bin/prune
COPY ./bin/start /usr/local/bin/start

# Override the upstream ENTRYPOINT (docker-entrypoint.sh) and CMD (mysqld) so the server runtime never starts in this image.
ENTRYPOINT ["/sbin/tini", "--"]

CMD ["/usr/local/bin/start"]
