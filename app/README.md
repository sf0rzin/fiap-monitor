# `app/` — ASP.NET application

The application mirrors FIAP's intranet stack and contains three projects:

```text
Monitoria.sln
src/
  Monitoria.Web/            ASP.NET MVC 5 intranet and monitoring panel
  Monitoria.SalaControl/    Dependency-free shared contracts and HMAC helpers
  Monitoria.ControlWorker/  .NET 8 Windows worker for health checks and commands
```

`Monitoria.Web` runs on **Windows and IIS**. The shared library targets .NET Standard 2.0 so both the .NET Framework 4.8 web application and the .NET 8 worker use the same contracts.

See [`docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md) for the request flow, security model, and deployment topology.
