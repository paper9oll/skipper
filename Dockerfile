ARG PHP_VERSION=8.5

FROM dunglas/frankenphp:1-php${PHP_VERSION}-bookworm AS runtime

ARG SQLSRV_VERSION=5.14.0
ARG REDIS_VERSION=6.3.0

WORKDIR /app

RUN groupadd --gid 1000 sail \
    && useradd --uid 1000 --gid sail --create-home --shell /bin/bash sail

COPY LICENSE /usr/share/doc/skipper/LICENSE
COPY THIRD_PARTY_NOTICES.md /usr/share/doc/skipper/THIRD_PARTY_NOTICES.md

ENV TZ=UTC
ENV LANG=C.UTF-8

# Install system dependencies
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        gosu \
        unzip \
        zip \
        ffmpeg \
        librsvg2-bin \
    && rm -rf /var/lib/apt/lists/*

# Install PHP extensions
RUN install-php-extensions \
    bcmath \
    gd \
    intl \
    mbstring \
    opcache \
    pcntl \
    redis-${REDIS_VERSION} \
    soap \
    zip \
    imagick \
    pdo_sqlite \
    @composer

# Install Microsoft ODBC Driver 18
RUN curl -fsSL \
        https://packages.microsoft.com/config/debian/12/packages-microsoft-prod.deb \
        -o /tmp/packages-microsoft-prod.deb \
    && dpkg -i /tmp/packages-microsoft-prod.deb \
    && rm /tmp/packages-microsoft-prod.deb \
    && apt-get update \
    && ACCEPT_EULA=Y apt-get install -y --no-install-recommends \
        msodbcsql18 \
        mssql-tools18 \
        unixodbc-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Microsoft PHP SQL Server drivers
COPY --from=ghcr.io/php/pie:bin /pie /usr/local/bin/pie

RUN pie install microsoft/sqlsrv:${SQLSRV_VERSION} \
    && pie install microsoft/pdo_sqlsrv:${SQLSRV_VERSION}

# Verify PHP runtime and extensions
RUN php -r 'exit(PHP_ZTS && extension_loaded("redis") && extension_loaded("sqlsrv") && extension_loaded("pdo_sqlsrv") ? 0 : 1);'

# Development image
FROM runtime AS development

ARG NODE_VERSION=24

# Install Node.js
RUN curl -fsSL https://deb.nodesource.com/setup_${NODE_VERSION}.x \
        | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# Configure application server
EXPOSE 8000

COPY docker/start-container /usr/local/bin/start-container
RUN chmod +x /usr/local/bin/start-container

ENTRYPOINT ["/usr/local/bin/start-container"]

CMD ["php", "artisan", "octane:frankenphp", "--host=0.0.0.0", "--port=8000"]
