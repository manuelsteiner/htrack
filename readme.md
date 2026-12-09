## HTrack

A nutrition tracking application.
### Docker

`docker-compose.yml` is for local development: PHP-FPM on Alpine and Caddy, with the source mounted into the containers. Run Composer and artisan in `php-fpm`, npm in `nodejs`. The app is on http://localhost:8000.

For production, `docker/php-fpm/Dockerfile` builds two images with the code, `vendor/` and the built assets inside:

```sh
docker build -f docker/php-fpm/Dockerfile --target app -t htrack-app .   # php-fpm
docker build -f docker/php-fpm/Dockerfile --target web -t htrack-web .   # Caddy, serves public/
```

`web` expects `app` under the hostname `php-fpm` and serves plain HTTP on port 80 for a reverse proxy in front of it. `app` needs `storage/` and the SQLite database on volumes, plus at least `APP_KEY`, `APP_URL`, `DB_CONNECTION=sqlite`, `DB_DATABASE`, `SESSION_DRIVER=file` and `CACHE_STORE=file`. On every start it creates missing folders and Passport keys, runs migrations and rebuilds the caches (`docker/php-fpm/entrypoint.sh`).
