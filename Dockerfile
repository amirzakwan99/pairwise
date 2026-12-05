FROM node:22-bookworm-slim AS frontend
WORKDIR /build/frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

FROM php:8.6-apache-bookworm AS php-base
RUN apt-get update && apt-get install -y --no-install-recommends libonig-dev \
    && rm -rf /var/lib/apt/lists/* \
    && docker-php-ext-install -j"$(nproc)" mbstring pdo_mysql \
    && a2enmod rewrite headers \
    && mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

FROM php-base AS backend
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
RUN apt-get update && apt-get install -y --no-install-recommends unzip \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /var/www/pairwise
COPY backend/composer.json backend/composer.lock ./
RUN composer install --no-dev --no-interaction --prefer-dist --no-autoloader --no-scripts
COPY backend/ ./
RUN composer dump-autoload --no-dev --no-interaction --optimize \
    && composer check-platform-reqs --no-dev

FROM php-base AS app
WORKDIR /var/www/pairwise
COPY --from=backend /var/www/pairwise/ ./
COPY --from=frontend /build/frontend/dist/ ./public/
COPY deploy/docker/apache.conf /etc/apache2/sites-available/000-default.conf
COPY --chmod=755 deploy/docker/start.sh /usr/local/bin/pairwise-start
RUN chown -R www-data:www-data storage bootstrap/cache && apache2ctl configtest
CMD ["pairwise-start"]
