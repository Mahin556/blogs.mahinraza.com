---
title: "How Floci Works: CLI vs. Native Binary vs. Docker Image Explained Simply"
description: "Clear up the confusion between the Floci CLI (floci), the standalone native binary (floci-aws), and the Docker image (floci/floci)—learn how each works, when Docker is required, and which one to use for local AWS testing."
date: 2026-12-17
category: "Platform & Systems Engineering"
tags:
  - Floci
  - AWS
  - Docker
  - Local Development
  - Testing
  - Cloud
  - DevOps
draft: false
---

When you first install Floci, however, the naming can be confusing because there are **three separate downloads** with overlapping names: the **Floci CLI (`floci`)**, the **Floci Native Binary (`floci-aws`)**, and the **Floci Docker Image (`floci/floci`)**.

Here is the simplest way to understand the difference: **two of them *are* the emulator, while the CLI is just a remote control for it.**

| Component | Package / Name | What It Actually Is | Does It Need Docker? |
| :--- | :--- | :--- | :--- |
| **Floci CLI** | `floci` | Official **controller** that starts/stops the emulator and configures your shell | **Yes** *(for `floci start`, because it runs the emulator inside a container)* |
| **Floci Docker Image** | `floci/floci` | The **emulator itself**, packaged as a container image | **Yes** *(runs inside Docker / Compose / Kubernetes)* |
| **Floci Native Binary** | `floci-aws` | The **emulator itself**, compiled as a ~40 MB standalone executable | **Optional** *(only needed for container-backed services like Lambda, RDS, or ECS)* |

> **Why Is the Binary Named `floci-aws`?** Because the command name `floci` is already taken by the CLI controller! Also note that `floci-aws` emulates **AWS** (`:4566`); Google Cloud has its own separate emulator project (`floci/floci-gcp` on port `:4588`).

---

## 1. Floci Docker Image (`floci/floci`)

The Docker image is the standard, officially recommended way to run Floci in **Docker Compose stacks**, **CI/CD pipelines**, and **Testcontainers** (with modules available for Java, Node.js, Python, .NET, and Go, plus a Helm chart for Kubernetes).

### Requirements & Image Variants

- **Docker 23.0 or newer:** Floci's image layers use `zstd` compression, so older Docker engines cannot pull them.
- **Docker Compose v2+:** Use `docker compose` (plugin syntax), not the legacy standalone `docker-compose` binary.
- **Use `floci/floci`:** The older `hectorvent/floci` image is retired and no longer receives updates.

| Image Tag | When to Use It |
| :--- | :--- |
| `floci/floci:latest` *(or `x.y.z`)* | Standard multi-arch image (~24 ms startup, ~13 MiB RAM) |
| `floci/floci:latest-compat` *(or `x.y.z-compat`)* | Bundles the **`aws` CLI** and **`boto3`** inside the container (same fast startup & memory!) |
| `floci/floci:latest-baseline` *(or `x.y.z-baseline`)* | ARM64-only build for older ARM CPUs without LSE instructions (e.g., Raspberry Pi 4) |
| `floci/floci:nightly` / `nightly-compat` | Bleeding-edge nightly builds |

### Quick Start With Docker Compose

Create a `compose.yaml` file (mount `/var/run/docker.sock` if you plan to test services that launch real containers, such as Lambda, RDS, ElastiCache, or ECS):

```yaml
services:
  floci:
    image: floci/floci:latest
    ports:
      - "4566:4566"
    volumes:
      # Optional: required only for Lambda, RDS, ElastiCache, ECS, etc.
      - /var/run/docker.sock:/var/run/docker.sock
```

Start the container (`docker compose up -d`), then point your terminal or SDK at `localhost:4566` (any AWS region and any non-empty credentials work):

```bash
export AWS_ENDPOINT_URL="http://localhost:4566"
export AWS_DEFAULT_REGION="us-east-1"
export AWS_ACCESS_KEY_ID="test"
export AWS_SECRET_ACCESS_KEY="test"

aws s3 mb s3://demo-bucket
```

---

## 2. Floci Native Binary (`floci-aws`)

If you **don't have Docker installed**, want the smallest possible footprint on a VM, or want Floci running quietly in the background as a `systemd` service, use the standalone **`floci-aws`** binary.

### Supported Platforms & System Requirements

Each GitHub release publishes a single self-contained binary per OS/architecture (along with SHA-256 checksums, keyless `cosign` bundles, and GitHub build-provenance attestations):

| Platform | Release Binary Name | Notes |
| :--- | :--- | :--- |
| **Linux x86_64** | `floci-aws-linux-amd64` | Requires **`glibc 2.34+`** (Ubuntu 22.04+, Debian 12+, RHEL 9+, AL2023) |
| **Linux ARM64** | `floci-aws-linux-arm64` | Standard ARM64 (`glibc 2.34+`) |
| **Linux ARM64 (No LSE)** | `floci-aws-linux-arm64-baseline` | For older ARM64 boards like Raspberry Pi 4 |
| **macOS Apple Silicon / Intel** | `floci-aws-darwin-arm64` / `floci-aws-darwin-amd64` | Clear browser quarantine via `xattr -d com.apple.quarantine floci-aws` |
| **Windows x86_64** | `floci-aws-windows-amd64.exe` | Runs natively without admin rights |

> **Older Linux / Alpine Note:** Distros with older `glibc` (RHEL 8, Amazon Linux 2) or `musl` libc (Alpine Linux) cannot run the native binary—use the `floci/floci` Docker image there instead.

### Installing & Running `floci-aws` on Linux

```bash
VERSION="x.y.z"   # Replace with the latest release tag (e.g. v0.4.0)
ASSET="floci-aws-linux-amd64"

curl -fsSLO "https://github.com/floci-io/floci/releases/download/$VERSION/$ASSET"
curl -fsSLO "https://github.com/floci-io/floci/releases/download/$VERSION/sha256sums.txt"
sha256sum --ignore-missing -c sha256sums.txt

mkdir -p ~/.local/bin
install -m 755 "$ASSET" ~/.local/bin/floci-aws

# Start the emulator directly (listens on 127.0.0.1:4566)
~/.local/bin/floci-aws
```

### What Works Without Docker vs. With Docker?

- **Without Docker installed:** Pure-software AWS services (**S3, SQS, SNS, DynamoDB, SSM, Secrets Manager, IAM**, etc.) work out of the box! At startup, Floci prints one clear warning listing container-backed services:
  - *Control plane works, but no backing DB/cluster container starts:* RDS, ElastiCache, MemoryDB, OpenSearch, Neptune, DocumentDB, MSK, EKS, EC2.
  - *Calls that trigger execution fail:* Lambda, ECS, CodeBuild, Batch, SageMaker, Athena, Redshift.
- **With Docker installed:** `floci-aws` automatically discovers your daemon via `DOCKER_HOST` → your active Docker context (Docker Desktop, OrbStack, Colima, Podman) → default socket. Any containers it launches are prefixed **`host-<port>`** so they never collide with another Floci instance.

### Configuration, Persistent Storage & `systemd`

`floci-aws` accepts the **exact same settings** as the Docker image via `FLOCI_*` environment variables, `-D` flags (e.g., `floci-aws -Dfloci.port=4567`), or `config/application.yml`:

- **Default state:** Stored **in-memory** (wiped on restart) and bound to `127.0.0.1:4566`.
- **Persistent state:** Set `FLOCI_STORAGE_MODE` to `persistent`, `hybrid`, or `wal` to save data under:
  - **Linux:** `~/.local/share/floci-aws`
  - **macOS:** `~/Library/Application Support/floci-aws`
  - **Windows:** `%LOCALAPPDATA%\floci-aws`
- **Custom path:** Set `FLOCI_STORAGE_PERSISTENT_PATH=/custom/path` *(required if you run two persistent binaries on different ports, since the default directory is not split by port)*.

To keep `floci-aws` running automatically on Linux as a user-level `systemd` service (`~/.config/systemd/user/floci-aws.service`):

```ini
[Unit]
Description=Floci Local AWS Emulator

[Service]
ExecStart=%h/.local/bin/floci-aws
Environment=FLOCI_STORAGE_MODE=persistent
Restart=on-failure

[Install]
WantedBy=default.target
```

```bash
systemctl --user enable --now floci-aws
```

*(Want to compile `floci-aws` from source? You'll need Java 25+, Maven 3.9+, and GraalVM or Mandrel, then run `make native-host` and `make native-install`.)*

---

## 3. Floci CLI (`floci`)

For everyday development on your laptop, the **Floci CLI** gives you the cleanest workflow: one command starts the emulator container, and one command configures your shell's AWS variables.

### Installation & Daily Workflow

- **macOS / Linux:** Install via Homebrew (`brew install`) or the official install script into `~/.local/bin`.
- **Windows (PowerShell, no admin needed):**
  ```powershell
  iwr https://floci.io/install.ps1 | iex
  ```

> **Does the Floci CLI Require Docker?** The `floci` CLI binary itself runs without Docker, **but `floci start` requires a running Docker daemon** because it launches the emulator inside a Docker container on port `4566` (it does not install Docker for you). If you don't want Docker at all, skip the CLI and run `floci-aws` from Section 2!

```bash
# 1. Start the Floci container and check health
floci start
floci status

# 2. Export AWS_ENDPOINT_URL and test credentials into your current shell
eval "$(floci env)"

# 3. Run normal AWS CLI commands against local Floci!
aws s3 mb s3://my-local-bucket

# 4. Wipe all resources cleanly—or stop and remove the container
floci reset
floci stop --remove
```

### Useful CLI Subcommands & Tips

- **Built-in helpers:**
  - `floci doctor` — Checks Docker socket access, port `4566` availability, and environment setup.
  - `floci reset` — Deletes all created resources inside the running emulator without restarting it.
  - `floci snapshot` — Saves and restores named state snapshots.
  - `floci update` — Self-updates the CLI *(use `brew upgrade floci` if installed via Homebrew)*.
  - `floci completion` — Generates tab completion for `bash` and `zsh`.
- **Shell & scripting tips:**
  - Use `floci env --shell fish` or `floci env --shell powershell` for non-POSIX shells.
  - Always pass **`-o text`** (`eval "$(floci env -o text)"`) if a profile sets `output: json`, and **never pass `-q`** to `floci env` (quiet mode suppresses the `export` statements!).
  - Use `-o json` (or `--json`) on `start`, `stop`, `restart`, and `status` in scripts; invalid flags exit with code `2`.

### Running Multiple Isolated Environments With Profiles

Need two completely separate local AWS accounts running at the same time? Create a named CLI profile (stored under `~/.floci/profiles/`):

```bash
# Create an isolated profile on port 14566 with its own persistent folder
floci aws config profile create team-b \
  --container floci-team-b \
  --port 14566 \
  --persist ~/.floci/data/team-b

# Start the profile container FIRST, then wire your shell once it is running
floci aws start --profile team-b
eval "$(floci aws env -o text --profile team-b)"
```

### Floci Web Console (UI)

Floci ships a browser console for inspecting the resources in your local emulator.

**Open it at:** `http://localhost:4566/_floci/ui`

- **Nothing runs at boot.** On your first visit, Floci pulls the console image, starts it as a **sidecar container** on its own Docker network, waits until it can reach Floci, then redirects your browser to the console (default host port **`4500`**).
- **No `ports:` entry needed** for the console. Docker publishes port `4500`, not Floci.
- **Docker socket required.** Floci starts the sidecar itself, so it needs `/var/run/docker.sock`. This applies when you run the plain image or compose file. If the UI won't start, check the socket first.
- The sidecar's logs are streamed into CloudWatch Logs under `/floci/ui`.

**Docker Compose with the socket mounted:**

```yaml
services:
  floci:
    image: floci/floci:latest
    ports:
      - "4566:4566"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
```

#### UI Configuration

All settings live under `floci.services.ui.*`, so they map to `FLOCI_SERVICES_UI_*` environment variables:

| Variable | Default | Description |
|---|---|---|
| `FLOCI_SERVICES_UI_ENABLED` | `true` | Enable the console sidecar |
| `FLOCI_SERVICES_UI_IMAGE` | `floci/floci-ui` | Console image to run |
| `FLOCI_SERVICES_UI_CONTAINER_NAME` | `floci-ui` | Name of the sidecar container |
| `FLOCI_SERVICES_UI_PORT` | `4500` | Host port the console is published on |
| `FLOCI_SERVICES_UI_BIND_ADDRESS` | *(none)* | Host interface for that port. Unset = all interfaces; use `127.0.0.1` when Floci itself is loopback-only |
| `FLOCI_SERVICES_UI_KEEP_RUNNING_ON_SHUTDOWN` | `false` | Leave the sidecar running when Floci stops |
| `FLOCI_SERVICES_UI_INTERNAL_PORT` | discovered, else `4500` | Port the console listens on inside its container |
| `FLOCI_SERVICES_UI_ENDPOINT_ENV` | *(none)* | Extra variable to repeat the Floci endpoint in, for consoles that read neither `AWS_ENDPOINT_URL` nor `FLOCI_ENDPOINT` |
| `FLOCI_SERVICES_UI_STATUS_PATH` | discovered, else `/api/health` | Path the readiness probe requests |

**Example: change the port and keep it local-only**

```yaml
services:
  floci:
    image: floci/floci:latest
    ports:
      - "127.0.0.1:4566:4566"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
    environment:
      FLOCI_SERVICES_UI_PORT: "4501"
      FLOCI_SERVICES_UI_BIND_ADDRESS: "127.0.0.1"
```

**Example: disable the UI**

```yaml
environment:
  FLOCI_SERVICES_UI_ENABLED: "false"
```

#### Running a Different Console

Any console that follows the **Floci console contract** works with just an image name. It must:

1. Listen on the port given in the `PORT` environment variable
2. Serve `GET /api/health`
3. Talk to Floci at `AWS_ENDPOINT_URL`

```yaml
environment:
  FLOCI_SERVICES_UI_IMAGE: acme/my-console:1.0
```

Third-party example (custom name and port):

```yaml
environment:
  FLOCI_SERVICES_UI_IMAGE: davireis/stackport:latest
  FLOCI_SERVICES_UI_CONTAINER_NAME: floci-stackport
  FLOCI_SERVICES_UI_PORT: "8080"
  FLOCI_SERVICES_UI_INTERNAL_PORT: "8080"
```

#### Troubleshooting

| Symptom | Fix |
|---|---|
| UI never starts | Confirm Docker is running and `/var/run/docker.sock` is mounted into the Floci container |
| SELinux host blocks the socket | Relabel the mount with `:z` or use `--security-opt label=disable` |
| Port `4500` already in use | Set `FLOCI_SERVICES_UI_PORT` to a free port. Floci's Azure and AWS consoles both default to 4500, so move one if you run both |

> **Native binary note:** the UI sidecar is a container too, so with `floci-aws` it needs a reachable Docker daemon. Without Docker, the emulator works but the web console can't start.

### Quick CLI Gotchas to Keep in Mind

1. **Wait for `start` before running `env` on a custom profile:** Until the profile container is actually running, `floci env` and `floci status` fall back to describing the default `:4566` instance.
2. **Calling `floci start` twice fails intentionally:** If the container is already up, use `floci status` or `floci restart`.
3. **Web Console (`http://localhost:4566/_floci/ui`):** Opening the browser UI spins up its own helper container on first visit, so it requires access to the Docker socket.
4. **Multi-cloud command groups:** The same CLI also includes command groups for other Floci emulators (`floci gcp`, `floci az`, and OCI), routing to `aws` by default.

---

## Which Way Should You Run Floci?

| Your Scenario | Best Choice | Why |
| :--- | :--- | :--- |
| **Daily local coding on a laptop (with Docker)** | **Floci CLI (`floci`)** | Fastest workflow—`floci start` + `eval "$(floci env)"`, plus easy profiles and snapshots |
| **CI/CD pipelines, Docker Compose, or Testcontainers** | **Docker Image (`floci/floci`)** | Easy to pin exact `x.y.z` tags and bundle cleanly alongside app containers |
| **VM or laptop *without* Docker, or ultra-low RAM** | **Native Binary (`floci-aws`)** | Runs S3, SQS, DynamoDB, SSM, and IAM as a single ~40 MB process with zero containers |
| **Testing Lambda, RDS, ECS, or ElastiCache *without* Docker** | *Not possible* | Those services run real database/runtime containers under the hood and require a Docker daemon |
| **Multiple isolated AWS sandboxes side by side** | **CLI Profiles** *(or `floci-aws` on custom ports)* | CLI profiles isolate containers/ports automatically; for binaries, give each its own port + `FLOCI_STORAGE_PERSISTENT_PATH` |

---

## Resources & Further Reading

- [Floci GitHub Repository](https://github.com/floci/floci)
- [Floci AWS Documentation](https://floci.io/floci/)
- [Floci Azure Documentation](https://floci.io/floci-az/)
- [Floci GCP Documentation](https://floci.io/floci-gcp/)
- [Floci OCI Documentation](https://floci.io/floci-oci/)
- [Floci CLI Guide](https://floci.io/floci/getting-started/aws-setup/?h=cli)
- [Floci AWS Service Guide](https://floci.io/floci/services/)
- [Floci Website](https://floci.io/)
- https://floci.io/aws/
- https://floci.io/az/
- https://floci.io/gcp/
- https://floci.io/oci/