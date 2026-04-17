# Docker container for MySQL Backup

A container that dumps an Oracle MySQL database on a cron schedule and uploads the backup to a remote storage provider using rclone. Built on top of the official `mysql` image so the client always matches the server version you pin.

> For MariaDB servers, use [docker-mariadb-backup](https://github.com/NialtoServices/docker-mariadb-backup) — MariaDB's client tools have diverged far enough from Oracle MySQL that cross-vendor dumps aren't reliable.

## How it works

On startup, the container snapshots its environment to a file (so cron jobs can access it), installs a crontab from the `BACKUP_SCHEDULE` variable (defaulting to midnight daily), and runs `crond` in the foreground. Each scheduled run:

1. Dumps the database using `mysqldump`, streamed through `zstd` to a `.sql.zst` file
2. Uploads the dump file to the configured rclone remote

A lockfile (`flock`) prevents overlapping runs, and failed backups can optionally send notifications to a webhook (e.g. Discord).

## Version selection

Pin the image tag to match your server's MySQL version: `:9.6` for the current innovation release, `:8.4` for the current LTS, `:8.0` for legacy LTS. Innovation clients are forward-compatible with earlier innovation servers in the same major line, so you don't need an exact point-release match.

## Configuration

### Environment variables

| Variable | Default | Description |
|---|---|---|
| `BACKUP_SCHEDULE` | `0 0 * * *` | Cron schedule for the backup job |
| `NOTIFY_FAILURE_WEBHOOK_URL` | | *(Optional)* Webhook URL for failure notifications |
| `NOTIFY_FAILURE_USERNAME` | | *(Optional)* Username for failure notifications |
| `MYSQL_HOST` | | MySQL server hostname |
| `MYSQL_PORT` | `3306` | MySQL server port |
| `MYSQL_USER` | | MySQL username |
| `MYSQL_PASSWORD` | | MySQL password |
| `MYSQL_DB` | | Database name to back up |
| `RCLONE_CONFIG` | `/root/.config/rclone/rclone.conf` | *(Optional)* Path to the rclone configuration file |
| `RCLONE_REMOTE` | | Rclone remote and path for uploads (e.g. `b2:my-bucket`) |

### MySQL user privileges

The `MYSQL_USER` account needs enough privileges for `mysqldump` to dump tables, routines, triggers, and events. `GRANT ALL ON <db>.*` alone is not sufficient on MySQL 8.0+ — dumping routines requires a global privilege to read `mysql.routines`. A working minimum:

```sql
GRANT SELECT, LOCK TABLES, SHOW VIEW, EVENT, TRIGGER, PROCESS ON *.* TO 'backup'@'%';
GRANT SELECT ON <db>.* TO 'backup'@'%';
```

Without the global grants, the dump aborts with `mysqldump: <user> has insufficient privileges to SHOW CREATE PROCEDURE`.

### Rclone configuration

To configure a remote interactively:

```sh
docker exec -it <container> rclone config
```

Mount a volume at the config file's parent directory to persist the configuration across container restarts. Set `RCLONE_CONFIG` to change the config file location.

## Running a manual backup

```sh
docker exec <container> /usr/local/bin/backup
```

## Restoring a backup

```sh
zstd -dc backup.sql.zst | mysql -h HOST -u USER -p DB
```

## License

This project is licensed under the Apache-2.0 License - see the LICENSE file for details.
