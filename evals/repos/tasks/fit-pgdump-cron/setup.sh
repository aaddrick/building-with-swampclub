#!/usr/bin/env bash
# A stable nightly backup script and its crontab entry.
set -e
mkdir -p ops
cat > ops/pg-backup.sh <<'S'
#!/usr/bin/env bash
set -euo pipefail
f=/var/backups/app-$(date +%F).sql.gz
pg_dump --no-owner app | gzip > "$f"
aws s3 cp "$f" s3://acme-db-backups/ --only-show-errors
find /var/backups -name 'app-*.sql.gz' -mtime +7 -delete
S
chmod +x ops/pg-backup.sh
echo '15 2 * * * /opt/app/ops/pg-backup.sh >> /var/log/pg-backup.log 2>&1' > ops/crontab
