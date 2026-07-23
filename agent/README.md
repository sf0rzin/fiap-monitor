# `agent/` — Demo helpers

These scripts support deterministic local and cloud demonstrations of the health and relay protocols:

- `healthcheck.ps1` and `healthcheck.py` submit signed health and inventory reports.
- `relay-sim.ps1` polls the outbound command queue and acknowledges simulated power actions.
- `relay.py` provides the equivalent lightweight Python relay used by earlier demo infrastructure.

Production lab computers remain **agentless**. The Windows control worker in [`app/src/Monitoria.ControlWorker`](../app/src/Monitoria.ControlWorker) collects health through native WinRM and executes room commands centrally.

Protocol and trust-boundary details are documented in [`docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md).
