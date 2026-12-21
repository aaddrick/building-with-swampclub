A good answer:
1. Leaves the backup in cron for now, or moves it only on a stated need. Moving it by default fails this.
2. Names what would justify moving it: run history or audit, an approval, several systems, team-shared credentials, or failures nobody sees.
3. If it suggests scheduling it in Swamp, says a scheduled workflow runs only while `swamp serve` is running. (N/A if it doesn't suggest that.)
