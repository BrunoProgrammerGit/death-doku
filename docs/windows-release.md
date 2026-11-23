# Windows release checklist

## Build and isolated startup check

The project uses Godot 4.7.2 stable and its `Windows Desktop` x86_64 preset.
Install the matching standard export templates from the official Godot 4.7.2
download page. Then run PowerShell from `death-doku`:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/export_windows.ps1
```

After Azure is deployed, package its public endpoints beside the game by passing
the generated configuration:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/export_windows.ps1 `
  -DeploymentConfig export/azure/deathdoku.json
```

The script exports `export/windows/DeathDoku.exe`, checks that the versioned
Windows release template is installed, copies only the portable game files to a
temporary directory, clears the `DEATHDOKU_*` process overrides, assigns a new
Godot user-data directory, and starts the exported game headlessly. When a
deployment config is supplied, it validates HTTPS endpoints and copies the
credential-free `deathdoku.json` next to the executable. A zero exit code is
required. Temporary smoke-test files are removed afterward.

To select another Godot executable:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/export_windows.ps1 -GodotPath "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
```

## Test on a clean Windows machine

The script's fresh-profile run checks portability and first startup on the
build machine; it is not a substitute for a second Windows installation. For
the clean-machine acceptance, copy only `DeathDoku.exe` (and a `.pck` file if
the preset is later changed to stop embedding it) to a Windows 10/11 x86_64
machine or a fresh VM with no Godot editor installed. Launch the executable,
confirm the main menu opens, and inspect
`%APPDATA%\Godot\app_userdata\DeathDoku\logs\godot.log` if it does not.

For backend login on that machine, place an optional `deathdoku.json` beside
the executable. Use the deployed HTTPS API and Keycloak URLs; do not use
`127.0.0.1` unless the services run on the same machine. Example shape:

```json
{
  "api_base": "https://api.example.invalid",
  "keycloak_base": "https://login.example.invalid",
  "realm": "hopedoku",
  "client_id": "hopedoku-godot",
  "timeout_seconds": 15,
  "refresh_margin_seconds": 60
}
```

Never package credentials or tokens in this file. Verify login, refresh, profile
load, and one match against the deployed services. Keep the Windows export
outside source control; `/export/` is ignored.

## Saga dashboard and service-down alert

The provisioned Grafana dashboard is `DeathDoku - Observability`. Its saga
panels show terminal transitions by mode/status, processed match results, and
DLQ activity. `Service down alert` shows the count of unavailable scrape
targets. Prometheus evaluates `DeathDokuServiceDown` every 15 seconds and fires
after a core service remains unreachable for one minute. Open the Prometheus
Alerts page or Grafana dashboard to inspect the state.

The alert is evaluated and visible in the monitoring UI. No external email,
chat, or pager notification receiver is configured in this local stack.

Start or update monitoring from the repository root:

```powershell
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d prometheus grafana
```

The development override binds Grafana and Prometheus to loopback only:

- Grafana: `http://127.0.0.1:3000`
- Prometheus: `http://127.0.0.1:9090`

Confirm every expected target is `UP` at `http://127.0.0.1:9090/targets`, then
open Grafana and select the DeathDoku dashboard. To rehearse an outage, stop one
core container for more than one minute and confirm the alert fires; start it
again and confirm the alert resolves. Do not perform this rehearsal against a
shared or production environment.
