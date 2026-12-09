#!/bin/sh
# Production entrypoint for the app image (docker/php-fpm/Dockerfile).
#
# storage/ and the SQLite database are volumes, so a fresh volume gets its
# folders, an empty database and Passport keys here. An existing one keeps
# everything: nothing below overwrites. Then migrations and caches, so a new
# image only needs a restart.
set -eu
cd /var/www

mkdir -p storage/app/public storage/framework/cache/data \
    storage/framework/sessions storage/framework/views storage/logs
db="${DB_DATABASE:-/var/www/database/database.sqlite}"
mkdir -p "$(dirname "$db")"
[ -f "$db" ] || touch "$db"
chown -R www-data:www-data storage "$(dirname "$db")" bootstrap/cache

as_app() { su-exec www-data "$@"; }

# Signing keys for the OAuth tokens (MCP connector). New keys log every
# client out, so keep storage/ across deploys.
[ -f storage/oauth-private.key ] || as_app php artisan passport:keys --no-interaction
as_app php artisan migrate --force --no-interaction
as_app php artisan optimize --no-interaction

exec "$@"
