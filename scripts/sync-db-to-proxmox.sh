#!/bin/bash
set -euo pipefail

# ==============================================================================
# MySQL Failover Sync Script (Pull from Biznet Gio Primary -> Proxmox Failover)
# Jalankan via Cronjob di VM Proxmox: */5 * * * * /opt/qurban-app/scripts/sync-db-to-proxmox.sh
# ==============================================================================

# Konfigurasi Primary (Biznet Gio VPS)
GIO_SSH_USER="ubuntu"
GIO_SSH_HOST="IP_PUBLIC_BIZNET_GIO"
GIO_SSH_KEY="/home/ubuntu/.ssh/id_ed25519"
GIO_MYSQL_CONTAINER="qurban-mysql"

# Konfigurasi Local Failover (Proxmox VM)
LOCAL_MYSQL_CONTAINER="qurban-mysql"
DB_NAME="qurban_db"
DB_ROOT_PASS="root_secret_password"
BACKUP_DIR="/tmp/qurban_db_sync"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
DUMP_FILE="${BACKUP_DIR}/qurban_sync_${TIMESTAMP}.sql.gz"

mkdir -p "${BACKUP_DIR}"

echo "[$(date)] Memulai sinkronisasi database dari Biznet Gio (${GIO_SSH_HOST})..."

# 1. Dump database dari container MySQL Biznet Gio via SSH secara konsisten (non-blocking)
ssh -i "${GIO_SSH_KEY}" -o StrictHostKeyChecking=no "${GIO_SSH_USER}@${GIO_SSH_HOST}" \
  "docker exec ${GIO_MYSQL_CONTAINER} mysqldump -u root -p'${DB_ROOT_PASS}' \
  --single-transaction --quick --routines --triggers ${DB_NAME} | gzip" > "${DUMP_FILE}"

# Validasi ukuran file dump tidak kosong
if [ ! -s "${DUMP_FILE}" ]; then
  echo "[$(date)] ERROR: File dump kosong! Sinkronisasi dibatalkan."
  rm -f "${DUMP_FILE}"
  exit 1
fi

# 2. Restore ke container MySQL lokal di Proxmox VE
echo "[$(date)] Melakukan restore ke container MySQL Proxmox..."
gunzip -c "${DUMP_FILE}" | docker exec -i "${LOCAL_MYSQL_CONTAINER}" \
  mysql -u root -p"${DB_ROOT_PASS}" "${DB_NAME}"

# 3. Bersihkan file dump sementara (simpan maksimal 3 snapshot terakhir)
ls -tp "${BACKUP_DIR}"/*.sql.gz | grep -v '/$' | tail -n +4 | xargs -I {} rm -- {}

echo "[$(date)] ✅ Sinkronisasi database ke Proxmox VE selesai!"
