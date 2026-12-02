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
| `PoolSpecs` | all | Pool name mask and compute for the clones: `NumCPU`, `CPS` (cores per socket), `RamMB`. Mask is matched as *contains*, no wildcards |
| `HVServers` | all | Connection Servers shown for selection. `Cust` is a free label |
| `GIVMs` | push_image | `Postfix` appended to the pool prefix to find golden images. Matched as *starts with*, no wildcards |
| `Messages` | send_message | Message texts. `{DateFull}` is replaced with the date and time entered at run |

### Naming convention

`hrz_viewapi_push_image.ps1` expects pool and GIVM names to share a prefix - the first two
dash-separated parts of the pool name:

```
Pool : site1-hrz-vd01   -> prefix 'site1-hrz'
GIVM : site1-hrz-givm01 -> starts with prefix + GIVMs.Postfix ('site1-hrz-givm')
```

All pools selected in one run must have the same prefix.

## Scripts

### Common behaviour

All scripts:

1. Load `hrz_push_image.json` and turn its top-level keys into variables. Stop if `PoolSpecs` is empty.
2. Show `HVServers` and ask for a Connection Server name and credentials.
3. Connect with `Connect-HVServer`; stop if the connection fails.
4. Do their work, then disconnect from all Horizon servers.

"Machines waiting for push image" below means machines returned by `Get-HVMachineToPushImage`:
operation `PUSH_IMAGE` in state `SCHEDULED`, with the name containing a `PoolSpecs` mask.
Every mask from `PoolSpecs` is queried and the results are combined.

Logoff and message scripts ask for confirmation (`Y/N`) before acting. Each session is handled
separately: if one fails (e.g. the user logged off in the meantime), a warning with a short reason
such as `SessionNotActiveException` is shown, the session is counted as skipped and the script goes on.
A summary of processed and skipped items is printed at the end.

### hrz_viewapi_push_image.ps1

Schedules push image for one or more instant-clone pools.

1. Lists all pools (`Get-HVPool`) and asks for pool names, comma-separated.
2. Builds the prefix from the pool names (first two dash-separated parts). All selected pools must
   have the same prefix, otherwise the script stops.
3. Searches all vCenter servers for golden images whose name starts with prefix + `GIVMs.Postfix`
   and that have at least one snapshot. Asks to choose one.
4. Lists the snapshots of the chosen GIVM and asks to choose one.
5. For each selected pool finds the `PoolSpecs` entry whose mask is contained in the pool name and
   calls `Set-HVPoolGIVM` with that entry's `NumCPU`, `CPS` and `RamMB`.

Notes:

- Push image is scheduled with the `Set-HVPoolGIVM` defaults: `WAIT_FOR_LOGOFF`, no vTPM.
  Only `WAIT_FOR_LOGOFF` without vTPM was tested.
- Each mask is expected to match only one pool. A pool that matches no mask, or several masks,
  is skipped with a warning.

### hrz_viewapi_push_image_count.ps1

Read-only. For each `PoolSpecs` mask, prints the mask and the number of machines waiting for push
image, then the total. Use it to track progress of a push.

### hrz_viewapi_push_image_send_message.ps1

Sends a message to users on machines waiting for push image.

1. Asks for a date (default: today, `dd.MM.yyyy`) and time (default: `22:00`) and replaces
   `{DateFull}` in `Messages` with `<date> <time>`.
2. Shows the messages with indexes and asks which one to send.
3. Finds machines waiting for push image, shows the count and the selected text, asks for confirmation.
4. Sends the message with type `WARNING` (`Send-HVSessionMessage`) to every machine that has a session.
   Machines without a session are skipped.

### hrz_viewapi_push_image_logoff_sesssions.ps1

Force logs off every session on machines waiting for push image, regardless of session state or age.
Machines without a session are skipped. Uses `Disconnect-HVSession` (forced logoff).

Use it at the deadline, when users had time to log off themselves.

### hrz_viewapi_push_image_logoff_sessions_bytime.ps1

Force logs off only stale **disconnected** sessions on machines waiting for push image.
Active sessions are never touched.

1. Asks for a threshold in hours.
2. Finds machines waiting for push image.
3. Gets all sessions (`Get-HVGlobalSession`) in state `DISCONNECTED` and keeps those disconnected
   at least threshold hours ago.
4. Matches these sessions to the machines by session ID and shows how many will be logged off.
5. After confirmation, force logs off each matched session.

Disconnected sessions without a disconnect time cannot be aged. The script reports them and leaves
them in `$SessionsNoDate` for manual review.

## Typical cycle

1. `hrz_viewapi_push_image.ps1` - schedule the push (with *wait for logoff*).
2. `hrz_viewapi_push_image_send_message.ps1` - warn users about the deadline.
3. `hrz_viewapi_push_image_count.ps1` - check how many machines are still pending.
4. `hrz_viewapi_push_image_logoff_sessions_bytime.ps1` - clean up stale disconnected sessions.
5. `hrz_viewapi_push_image_logoff_sesssions.ps1` - force the rest at the deadline.

## Encoding

Keep `hrz_viewapi_push_image_send_message.ps1` in UTF-8 with BOM, and save `hrz_push_image.json` in UTF-8
if messages are not in English. `send_message` reads the config with `-Encoding UTF8`.
