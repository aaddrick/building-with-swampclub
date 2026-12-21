# Shape: Hosts and devices

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** the thing you operate is a machine or a device reached over a transport rather than a vendor API: a fleet of Linux hosts over SSH, a Proxmox or ESXi node, a Raspberry Pi, a switch CLI, an ESP32 on USB serial, a keyboard over raw HID, a robot vacuum over MQTT, a KVM, the laptop Swamp runs on.

Routing: vendor HTTP API → `api-wrappers.md`; SSH, serial or local shell → here; the job is inventory or diff → `discovery-and-drift.md`. Proxmox, libvirt, TrueNAS, UniFi and MikroTik appear in all three; grep `projects/` by product.

## The shape

```
official first: SSH commands, file copy, port forwards → @swamp/ssh; check/apply config → @swamp/cfgmgmt
  (see prior-art/projects/official.md); graft a method onto them before writing a transport
definition: transport settings (sshUser, sshKey, port, device path) as globalArguments; secrets from a vault
  → read (no root, no writes)        one resource per host or device: status ok | unreachable | error,
                                     unread fields left empty (never guessed, never "clean")
  → fan out inside ONE method        a loop over hosts, not N parallel calls on one definition (one lock)
  → act (dryRun default)             only on hosts the read found; validate config → back up → apply
                                     → restart → health check → roll back on failure
  → record the action result and the device state as separate facts
  → workflow: assert steps judge the readings; serve fanOut or workers when the step must run ON the host
```

Write the sketch below only when `@swamp/ssh` does not fit, for example a custom probe that parses its own output. Syntax from `../building-with-swampclub/reference/behaviors.md` and `../building-with-swampclub/reference/workflows.md`. The probe and names are placeholders. The loop is sequential for clarity: with `ConnectTimeout=10`, 60 dead hosts take about 10 minutes, so use a bounded `Promise.all` for large fleets. The `scan` / `scanFleet` / `user@host` / `dryRun` conventions copy the official `@swamp/cve/*` scanners (https://swamp-club.com/cve/dirtyfrag).

```ts
// extensions/behaviors/disk_probe.ts   (placeholder probe)
import { z } from "npm:zod@4";

const Probe = z.object({
  host: z.string(),
  status: z.enum(["ok", "unreachable", "error"]),
  usedPercent: z.number().nullable().describe("null when not read; never 0 by default"),
  checkedAt: z.string(),
});

export const behavior = {
  type: "@yourcollective/disk-probe",
  version: "2026.12.20.1",
  globalArguments: z.object({
    sshUser: z.string().describe("Login for plain host entries"),
    sshKey: z.string().describe("Path to the private key"),
  }),
  resources: {
    probe: { description: "Root filesystem use on one host", schema: Probe, lifetime: "infinite" as const, garbageCollection: 50 },
  },
  methods: {
    scanFleet: {
      description: "Read root filesystem use on each host over SSH; one resource per host",
      kind: "read",
      arguments: z.object({ hosts: z.array(z.string()).describe("host or user@host") }),
      // deno-lint-ignore no-explicit-any
      async execute(args: { hosts: string[] }, ctx: any) {
        const { sshUser, sshKey } = ctx.globalArgs;
        const dataHandles = [];
        for (const host of args.hosts) {                       // one method, one lock
          const target = host.includes("@") ? host : `${sshUser}@${host}`;
          const { code, stdout } = await new Deno.Command("ssh", {
            args: ["-i", sshKey, "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", target, "df", "--output=pcent", "/"],
            clearEnv: true,                                     // do not leak SWAMP_API_KEY to the child
            env: { PATH: Deno.env.get("PATH") ?? "", HOME: Deno.env.get("HOME") ?? "" },
          }).output();
          const pct = parseInt(new TextDecoder().decode(stdout).split("\n")[1] ?? "", 10);
          const status = code === 255 ? "unreachable" : (code !== 0 || isNaN(pct)) ? "error" : "ok";
          dataHandles.push(await ctx.writeResource("probe", host.replace(/[@.:]/g, "-"), {
            host, status, usedPercent: status === "ok" ? pct : null, checkedAt: new Date().toISOString(),
          }));
        }
        return { dataHandles };
      },
    },
  },
};
```

```yaml
# workflow job: collect, then assert (raw CEL in expr, no ${{ }})
jobs:
  - name: disks
    steps:
      - name: scan
        task:
          type: behavior
          behavior: fleet-disks
          methodName: scanFleet
          inputs:
            hosts: ${{ inputs.hosts }}
      - name: web1-has-room
        dependsOn: [{ step: scan, condition: { type: succeeded } }]
        task:
          type: assert
          expr: data.latest("fleet-disks", "web1").attributes.status == "ok" && data.latest("fleet-disks", "web1").attributes.usedPercent < 90
          message: "web1 was read and its root filesystem is under 90%"
          severity: medium
```

## Variants

- **Fleet scan and mitigate**: `scan` on this machine without root, `scanFleet` over SSH with `sshUser`/`sshKey` global arguments and `user@host` overrides, `mitigate` dry-run by default. The official `@swamp/cve/*` scanners all use it; community copies include [@aaronge/apt-inventory](https://swamp-club.com/extensions/@aaronge/apt-inventory) (pending upgrades cross-checked against CVEs, gated installs) and [@dmc/patch](https://swamp-club.com/extensions/@dmc/patch) (snapshot guard, health check, auto-rollback).
- **Check/apply config management over SSH**: every type reports compliant, non-compliant, applied or failed, and a failed convergence fails the workflow step. Use the official [@swamp/cfgmgmt](https://swamp-club.com/extensions/@swamp/cfgmgmt) (36 types). Its community precursor [@adam/cfgmgmt](https://swamp-club.com/extensions/@adam/cfgmgmt) has the same description and 36 types (files, templates, packages, systemd, users); [@josephholsten/freebsd](https://swamp-club.com/extensions/@josephholsten/freebsd) does pkg, sysrc and services.
- **Validate, back up, apply, roll back**: gate the restart on the daemon's own config check. FreeRADIUS on `radiusd -C` ([@shrug/freeradius](https://swamp-club.com/extensions/@shrug/freeradius)), borgmatic on config validate ([@shrug/borgmatic](https://swamp-club.com/extensions/@shrug/borgmatic)), Caddy routes with drift checks and private backups ([@jpisgeek/caddy](https://swamp-club.com/extensions/@jpisgeek/caddy)), agent config with backup/edit/validate/restart ([@mgreten/hermes-config](https://swamp-club.com/extensions/@mgreten/hermes-config)).
- **Transport primitive as its own type**: run argv, push bytes atomically, wait for host keys under an explicit policy ([@randybias/ssh-host](https://swamp-club.com/extensions/@randybias/ssh-host)); exec and upload over NATS with a host agent ([@retr0h/nats](https://swamp-club.com/extensions/@retr0h/nats)); one instance per OpenVPN tunnel ([@rogueco/vpn-tunnel](https://swamp-club.com/extensions/@rogueco/vpn-tunnel)); WinRM ([@tagur/powershell](https://swamp-club.com/extensions/@tagur/powershell)); one privileged operation without hand-written sudo ([@svendowideit/sudo](https://swamp-club.com/extensions/@svendowideit/sudo)). For plain command, copy and forward over SSH, use the official [@swamp/ssh](https://swamp-club.com/extensions/@swamp/ssh) (hosts declared once, targeted by name, tag or CEL, run in parallel, one result resource per host). The most-pulled community SSH package, [@keeb/ssh](https://swamp-club.com/extensions/@keeb/ssh), is skills-only.
- **Transport-neutral type**: one type over REST or over SSH. Proxmox through the API with a token or `pvesh` on the node ([@stateless/proxmox](https://swamp-club.com/extensions/@stateless/proxmox)); libvirt over SSH or a local URI ([@bad-at-naming/libvirt](https://swamp-club.com/extensions/@bad-at-naming/libvirt)); env vars over SSH or a `localMode` flag ([@mgreten/hermes-env](https://swamp-club.com/extensions/@mgreten/hermes-env)).
- **Serial, USB and HID devices**: a JSON line protocol on ESP32-S3 ([@vcjdeboer/esp32-s3](https://swamp-club.com/extensions/@vcjdeboer/esp32-s3)); one instance per Flipper Zero with port auto-detect ([@magistr/flipper-zero](https://swamp-club.com/extensions/@magistr/flipper-zero)); QMK keymaps over raw HID with backup, diff, apply and restore ([@keeb/via](https://swamp-club.com/extensions/@keeb/via)); a raw serial console primitive ([@shrug/serial-port](https://swamp-club.com/extensions/@shrug/serial-port)).
- **LAN and MQTT devices**: Valetudo vacuums over Homie MQTT ([@mgreten/valetudo](https://swamp-club.com/extensions/@mgreten/valetudo)); HomeKit through a pure TypeScript HAP implementation ([@bixu/homekit](https://swamp-club.com/extensions/@bixu/homekit)); Govee over the UDP LAN API ([@keeb/govee](https://swamp-club.com/extensions/@keeb/govee)); a Ruckus controller's interactive CLI driven by a prompt-matching state machine ([@easel/ruckus](https://swamp-club.com/extensions/@easel/ruckus)).
- **One instance per unit**: one definition per systemd unit ([@aaronge/systemd-panel](https://swamp-club.com/extensions/@aaronge/systemd-panel)), per Firecracker microVM socket ([@magistr/firecracker](https://swamp-club.com/extensions/@magistr/firecracker)). Use separate definitions when units must run in parallel.
- **Narrow reads for unattended agents**: `docker ps` over SSH and nothing else ([@sntxrr/docker-ps](https://swamp-club.com/extensions/@sntxrr/docker-ps)); log tails from a fixed allowlist with redaction ([@sntxrr/log-tail](https://swamp-club.com/extensions/@sntxrr/log-tail)); listening ports as a pre-flight ([@kitquiet/host-ports](https://swamp-club.com/extensions/@kitquiet/host-ports)).
- **Install and converge the machine Swamp runs on**: idempotent install-or-upgrade for Ollama, nvm, opencode and more from @svendowideit; dotfiles with plan/apply on local or SSH machines ([@puddleworks/dotfiles](https://swamp-club.com/extensions/@puddleworks/dotfiles)); macOS launchd daemons ([@bixu/launchd](https://swamp-club.com/extensions/@bixu/launchd), 48,091 pulls, likely including automated pulls).
- **Read-only host telemetry as typed data**: Pi throttle, PMIC rails, fan RPM, RTC drift, PCIe link width as one small extension each from @aaronge, each a versioned resource for asserts and CEL joins ([@aaronge/host-health](https://swamp-club.com/extensions/@aaronge/host-health)).

## Field lessons

- Fan out inside one method. Parallel calls on one definition wait for its lock and run one at a time (they fail only past the lock timeout); use separate definitions only for work that must run in parallel. Generated CLAUDE.md rule 6 (https://github.com/jhuntwork/swamp-extensions); https://swamp-club.com/manual/how-to/reuse-a-behavior-with-the-factory-pattern
- Report an unreachable host as `unreachable` or `error`, never as clean. An unread CPU flag is `unknown`, never safe. Swamp Club CVE pages: https://swamp-club.com/cve/php-rce-2026-10 ; https://swamp-club.com/cve/java4shell
- Leave a field you could not read empty, not guessed, so a failed probe is a visible gap. @jpisgeek: https://blog.slogd.net/posts/fleet-primitives/. "Zero cameras is a valid result" ([@aaronge/rpi-camera](https://swamp-club.com/extensions/@aaronge/rpi-camera)).
- Mitigate only hosts whose SSH key is already known; run `scanFleet` first. Do not patch containers in place; report the image rebuild. https://swamp-club.com/cve/emudhra ; https://swamp-club.com/cve/http2shell
- Record "the action was accepted" apart from "the device reached the state". @mgreten: a wrong broker produced 7,625 MQTT errors before anyone noticed (reported). https://matgreten.dev/posts/the-robot-vacuum-needed-a-contract/
- Make every step of a build say whether it is safe to continue and where to look on failure. A "WORKGROUP joined" message hid a failed domain join. @jpisgeek: https://blog.slogd.net/posts/swamp-cluster-vms/
- Drive the device over its plain transport (SSH, serial) before fighting an "approved" vendor path. @jpisgeek: "a full day or two" lost (reported). https://blog.slogd.net/posts/eleven-fails-and-a-robot/. When the device is off the network, fail loudly: https://blog.slogd.net/posts/clover-swamp-demo/
- Encode the expert path, not the obvious command. `docker image prune` never touches build cache: in one reclaim, 59.5 GB of 77 GB was build cache (reported, [@sntxrr/docker-reclaim](https://swamp-club.com/extensions/@sntxrr/docker-reclaim), dry run unless `apply: true`).
- Validate config before a restart, keep a backup, and roll back on failure. Seen in @shrug/freeradius, @shrug/borgmatic, @mgreten/hermes-config, @shrug/machinectl (atomic writes with backup).
- `Deno.open()` on a device node such as `/dev/ttyUSB0` does not work in the compiled binary. Use `Deno.Command("cat", ...)` or `stty`. To reach a device on a specific machine, run the step on a worker on that machine with placement labels. https://swamp-club.com/manual/reference/extensions/behavior#runtime-permissions
- On `swamp serve`, use `fanOut` for "run on every host", not `forEach` or affinity, and mark SSH and `kubectl` steps `writes: true` so a dropped socket does not re-dispatch them. https://swamp-club.com/manual/reference/remote-execution/fan-out ; https://swamp-club.com/manual/reference/remote-execution/failure-semantics#write-bearing-steps. See `../building-with-swampclub/reference/serve-and-remote.md`.
- An interactive first-run bootstrap and systemd `Restart=on-failure` cannot coexist: the restart loop kept requesting new device codes. thepotato.tech: https://thepotato.tech/posts/swamp-as-a-service/
- Machine setup as a Swamp repo works, but installing Swamp cannot be a Swamp step. Guard optional tools, and read real configs over SSH instead of guessing. @sntxrr: https://blog.sntxrr.dev/swampstrap-swamp-cant-install-swamp/
- Very high pull counts here are tutorial or automated pulls: [@stack72/system-extensions](https://swamp-club.com/extensions/@stack72/system-extensions) (271,058) and [@webframp/system](https://swamp-club.com/extensions/@webframp/system) (188,077) are small shell-out diagnostics (`df`, `free`, `ps`). Read them for the method layout, not as design leaders.

## Flagships

**@swamp/cve/dirtyfrag** (official, 1,596 pulls). The canonical fleet shape. `scan` checks this machine without root; `scanFleet` takes a comma-separated host list and runs the scan over SSH in parallel, with `sshUser` and `sshKey` as global arguments and `user@host` for exceptions; `mitigate` re-scans, skips clean hosts, and is a dry run until `dryRun=false`. A host where sudo would prompt is reported as failed and nothing runs. Results come back as a per-host table. Its siblings under `@swamp/cve/*` reuse the same layout. [registry](https://swamp-club.com/extensions/@swamp/cve/dirtyfrag) · [advisory](https://swamp-club.com/cve/dirtyfrag) · [source](https://github.com/swamp-club/swamp-extensions)

**@swamp/cfgmgmt** (official, 29,117 pulls). Start here for configuration management over SSH. [registry](https://swamp-club.com/extensions/@swamp/cfgmgmt) · [source](https://github.com/swamp-club/swamp-extensions)

**@adam/cfgmgmt** (312 pulls), the community precursor of `@swamp/cfgmgmt` with a near-identical description. SSH configuration management for Linux and macOS as 36 types: node facts, files, EJS templates, lines, links, `exec` with `onlyIf`/`notIf` guards, systemd, apt/dnf/pacman/homebrew, users, groups and more. Every type follows check/apply, is idempotent, and reports compliant, non-compliant, applied or failed; a convergence failure fails the workflow step so the workflow can react. Read the official one first; this one has no public repo. [registry](https://swamp-club.com/extensions/@adam/cfgmgmt)

**@mgreten/valetudo** (34 pulls). Discovers and controls Valetudo robot vacuums over Homie MQTT, with capability-aware commands. The write-up explains why the behavior keeps the broker's acknowledgement apart from the vacuum's actual state, after a wrong broker produced 7,625 errors unnoticed (reported). Read it before you wrap any device that answers asynchronously. [registry](https://swamp-club.com/extensions/@mgreten/valetudo) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions) · [write-up](https://matgreten.dev/posts/the-robot-vacuum-needed-a-contract/)

Full list: `projects/hosts-and-devices.md`.

Related shapes: `api-wrappers.md` (when the device has a vendor API), `discovery-and-drift.md` (fleet inventory and boot-config drift), `vault-and-datastore-providers.md` (keys and tokens for the transport). Workers and placement: `../building-with-swampclub/reference/serve-and-remote.md`.
