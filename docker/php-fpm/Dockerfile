# syntax=docker/dockerfile:1
#
# One Dockerfile, two uses:
#
#   dev:       docker-compose.yml; the source is bind-mounted, Composer and
#              artisan run inside the container.
#   app, web:  production images with the code, vendor/ and the built
#              assets baked in. app runs php-fpm, web is Caddy serving
#              public/ and passing PHP to app. State (storage/, the SQLite
#              database) lives on volumes; see docker/php-fpm/entrypoint.sh.
#
# Images are pinned by tag and digest. Re-pin deliberately when bumping.

ARG user=htrack
ARG uid=1000

# Every extension htrack needs (composer.lock asks for ctype, dom, fileinfo,
# filter, iconv, mbstring, openssl, session, sodium, tokenizer; the database
# needs pdo_sqlite) is compiled into the official image already, so unlike
# the old Debian image there is no compiler, no pecl and no apt here.
FROM php:8.5.14-fpm-alpine@sha256:62255a05502384823e12c0bc74adf9b02c18b697c0a3d0d769f649cb2630b3c9 AS base
WORKDIR /var/www

FROM composer:2.11.3@sha256:faffbcaa22e8687143d4d26d474105f78a9ab13cd2835e3292b52d2768d75e50 AS composer

# --- development ------------------------------------------------------------

FROM base AS dev
ARG user
ARG uid
RUN apk add --no-cache git unzip
COPY --from=composer /usr/bin/composer /usr/bin/composer
# busybox adduser's -G sets the primary group only; the two-argument
# addgroup adds the supplementary www-data membership.
RUN addgroup -g $uid $user && \
    adduser -D -u $uid -G $user -h /home/$user $user && \
    addgroup $user www-data
USER $user

# --- production -------------------------------------------------------------

FROM node:22.23.5-alpine@sha256:4e5e4d771c83a7427bf92fa7706b43a3bb0e0374ff2583319a4af2e46e05e694 AS assets
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY vite.config.js ./
COPY resources ./resources
COPY public ./public
RUN npm run build

FROM base AS vendor
RUN apk add --no-cache git unzip
COPY --from=composer /usr/bin/composer /usr/bin/composer
# Dependencies first, so a code-only change reuses this layer.
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction --no-progress
COPY . .
# The source may come from a read-only location (a Nix store path, as on
# the infra VMs), and COPY keeps those modes. Give the owner write access
# back, or bootstrap/cache stays unwritable for Laravel's caches.
RUN chmod -R u+w . && \
    composer dump-autoload --optimize --no-dev --no-interaction

FROM base AS app
RUN apk add --no-cache su-exec && \
    cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
COPY --from=vendor /var/www /var/www
COPY --from=assets /app/public/build /var/www/public/build
# storage/ is a volume in production; bootstrap/cache gets the config,
# route and view caches at every start.
RUN rm -rf storage && mkdir storage && chown www-data:www-data storage bootstrap/cache
COPY docker/php-fpm/entrypoint.sh /usr/local/bin/htrack-entrypoint
ENTRYPOINT ["htrack-entrypoint"]
CMD ["php-fpm"]
HEALTHCHECK --interval=30s --timeout=3s CMD pgrep -f 'php-fpm: master process' >/dev/null

FROM caddy:2.11.9-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0 AS web
COPY docker/caddy/Caddyfile /etc/caddy/Caddyfile
# Caddy serves static files itself and checks that a PHP script exists
# before passing the request on, so it needs public/ (index.php included).
COPY --from=app /var/www/public /var/www/public
