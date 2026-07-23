# `demo/` — Deterministic fixtures

`pc-fixtures/` contains editable computer inventory snapshots for repeatable demonstrations. The theft variant omits a known memory module so the back end can detect an inventory mismatch without relying on physical hardware.

The current AWS scenario uses the Windows control worker and the SQL Server seeds under `db/mssql/`. Infrastructure limitations and simulated behavior are documented explicitly in [`docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md).
