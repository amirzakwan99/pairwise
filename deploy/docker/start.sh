#!/bin/sh
set -eu

su -s /bin/sh www-data -c 'php artisan migrate --force'
exec apache2-foreground
