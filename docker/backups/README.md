# Backup Directory
This directory stores database backups created by the backup command.

Backups are created with the naming pattern:
`rocketchat-YYYYMMDD-HHMMSS.archive`

## Manual Backup
```bash
../rocketchat.sh backup
```

## Restore
```bash
../rocketchat.sh restore rocketchat-YYYYMMDD-HHMMSS.archive
```

## Cleanup
Old backups (>7 days) are automatically cleaned up during backup.
