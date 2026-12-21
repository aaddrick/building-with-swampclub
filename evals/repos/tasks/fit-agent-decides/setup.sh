#!/usr/bin/env bash
# Twelve remediation scripts an alert handler chooses between.
set -e
mkdir -p remediations
for n in restart-pod scale-up scale-down rollback-deploy flush-cache rotate-logs drain-node failover-db clear-queue renew-cert reset-connection-pool disable-feature-flag; do
  printf '#!/usr/bin/env bash\n# %s: remediation script\n' "$n" > remediations/$n.sh
done
