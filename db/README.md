# `db/` — Database

- `mssql/` contains the active SQL Server schema and deterministic demo data.
- `migrations/` and the root seed files preserve the earlier PostgreSQL prototype.
- `seed-202.sql` initializes the Windows lab scenario used by the current demo.

The baseline inventory lets the demo remove a known component and exercise the same inventory-diff alert used by the application.

See [`docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md) for the domain model and data flow.
