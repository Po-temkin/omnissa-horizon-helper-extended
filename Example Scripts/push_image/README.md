# Push image examples

Interactive scripts for an Instant Clone push-image cycle: push a new golden image (GIVM) snapshot,
track machines waiting for it, notify users and log off their sessions.

## Requirements

- `Omnissa.VimAutomation.HorizonView`
- `Omnissa.Horizon.Helper` (available by name, i.e. in `$env:PSModulePath`)
- `Omnissa.Horizon.Helper.Extended` - loaded from this repository (`..\..\Omnissa.Horizon.Helper.Extended`)

## Configuration

Copy `hrz_push_image.json.example` to `hrz_push_image.json` (next to the scripts) and fill it in.
`hrz_push_image.json` is in `.gitignore`. Every top-level key becomes a variable in the script session.

| Key | Used by | Description |
|---|---|---|
| `PoolSpecs` | push_image, count, logoff_sessions_bytime | Pool name mask and compute for the clones: `NumCPU`, `CPS` (cores per socket), `RamMB`. Mask is matched as *contains*, no wildcards |
| `HVServers` | all | Connection Servers shown for selection. `Cust` is a free label |
| `GIVMs` | push_image | `Postfix` appended to the pool prefix to find golden images (`-like`, wildcards allowed) |
| `Messages` | send_message | Message texts. `{DateFull}` is replaced with the date and time entered at run |

### Naming convention

`hrz_viewapi_push_image.ps1` expects pool and GIVM names to share a prefix - the first two
dash-separated parts of the pool name:

```
Pool : site1-hrz-vd01   -> prefix 'site1-hrz'
GIVM : site1-hrz-givm*  -> prefix + GIVMs.Postfix
```

All pools selected in one run must have the same prefix.

## Scripts

All scripts prompt for a Connection Server from `HVServers` and credentials, and disconnect at the end.

| Script | What it does |
|---|---|
| `hrz_viewapi_push_image.ps1` | Select pools, a GIVM and its snapshot, then schedule push image with `Set-HVPoolGIVM`, applying CPU/RAM from the matching `PoolSpecs` entry |
| `hrz_viewapi_push_image_count.ps1` | Count machines with a scheduled push image (`PUSH_IMAGE` / `SCHEDULED`) per `PoolSpecs` mask |
| `hrz_viewapi_push_image_send_message.ps1` | Send a message from `Messages` to users on machines waiting for push image. Prompts for date (default today) and time (default `22:00`) |
| `hrz_viewapi_push_image_logoff_sesssions.ps1` | Force log off all sessions on machines waiting for push image |
| `hrz_viewapi_push_image_logoff_sessions_bytime.ps1` | Force log off only **disconnected** sessions older than the entered threshold (hours) on machines waiting for push image |

Logoff and message scripts ask for confirmation (`Y/N`) before acting. Sessions that ended in the
meantime are skipped with a short reason, e.g. `SessionNotActiveException`.

`send_message` and `logoff_sesssions` use a hardcoded `$Mask` at the top of the script - adjust it
to your pool names.

## Typical cycle

1. `hrz_viewapi_push_image.ps1` - schedule the push (with *wait for logoff*).
2. `hrz_viewapi_push_image_send_message.ps1` - warn users about the deadline.
3. `hrz_viewapi_push_image_count.ps1` - check how many machines are still pending.
4. `hrz_viewapi_push_image_logoff_sessions_bytime.ps1` - clean up stale disconnected sessions.
5. `hrz_viewapi_push_image_logoff_sesssions.ps1` - force the rest at the deadline.

## Encoding

Keep `hrz_viewapi_push_image_send_message.ps1` in UTF-8 with BOM, and save `hrz_push_image.json` in UTF-8
if messages are not in English. The config is read with `-Encoding UTF8`.
