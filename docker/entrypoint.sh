#!/bin/sh
set -e

role=${1:-app}

if [ "$role" = "app" ]; then
    php artisan config:cache
    php artisan route:cache
    php artisan view:cache
    php-fpm -D
    exec nginx -g "daemon off;"
elif [ "$role" = "worker-redeem" ]; then
    # Worker prioritas tinggi untuk validasi scan QR & cetak struk POS
    exec php artisan queue:work redis --queue=high,default --sleep=1 --tries=3
elif [ "$role" = "worker-backup" ]; then
    # Worker untuk sinkronisasi snapshot data ke node failover Proxmox
    exec php artisan queue:work redis --queue=sync --sleep=5 --tries=3
else
    exec "$@"
fi
