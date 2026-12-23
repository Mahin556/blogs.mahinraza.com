---
title: "Devbox Complete Guide: All the Power of Nix in Simple JSON (Zero Nix Code Needed)"
description: "A complete, beginner friendly guide to Devbox written in simple language. Learn why raw Nix is hard to adopt, how Devbox isolates project tools with devbox.json and devbox.lock, package search tips and gotchas, environment variables, init hooks, CI/CD with GitHub Actions, local services, Devcontainers, Dockerfiles, direnv, and honest pros and cons."
date: 2026-12-23
tags:
  - Devbox
  - Nix
  - Local Development
  - DevOps
  - CI/CD
  - Kubernetes
  - Developer Experience
  - Reproducibility
draft: false
---

Every developer and DevOps engineer runs into the same three headaches when working on multiple projects:

1. **Laptop clutter:** You need a CLI tool like `timoni`, `helm`, or `crossplane-cli` for one project. You install it globally on your laptop, forget about it, and a year later your machine is packed with dozens of leftover tools.

2. **Version clashes:** Project A requires **Node.js 18** and **`kubectl` 1.28**, while Project B requires **Node.js 22** and **`kubectl` 1.31**. Upgrading a global package for Project B breaks Project A.

3. **"It works on my machine":** Your scripts run fine on your macOS laptop, then fail on a teammate's Linux machine or in GitHub Actions because their CLI versions are slightly older.

People usually try to fix this in one of three ways, and all three have downsides:
- **Language version managers (`nvm`, `pyenv`, `tfenv`, `gvm`):** You have to install a separate manager for every tool, and dozens of DevOps CLIs (`kubectl`, `helm`, `jq`, `kind`, `gh`) don't have one at all.
- **Docker containers or Virtual Machines:** Great for running servers, **clunky for daily terminal work**. Containers eat gigabytes of RAM on macOS and Windows, require volume mounts, and fight with your local SSH keys, Git config, and code editor.
- **[Raw Nix (`nix-shell` / Flakes)](/posts/2026-12-22-nix-shell-guide):** Fast, native, and reproducible, **but famously hard to learn**.

---

## 1. Why Raw Nix Is Hard (And How Devbox Solves It)

If Nix already solves version clashes without Docker, why doesn't every team use Nix?

Because raw Nix has a steep barrier to entry:
- **Custom programming language:** To configure a project, you have to learn the Nix functional language (`shell.nix`, `flake.nix`, derivations, inputs, outputs, hashes).
- **Confusing documentation:** Official Nix docs often assume you already understand Nix internals, leaving beginners frustrated.
- **Steep time investment:** Most developers just want Node 20 and `kubectl` 1.31 in five seconds. They don't want to spend two weeks studying a package manager!

In software engineering, when a powerful technology is too complicated for daily use, **friendly abstractions take over**:
- Most of us don't manage raw hypervisors directly; we launch cloud VMs like **AWS EC2**.
- Most of us don't compile the Linux kernel from scratch; we install **Ubuntu** or **Fedora**.
- Many teams use higher-level developer platforms on top of **Kubernetes** instead of writing raw boilerplate.

**Devbox is that friendly abstraction layer on top of Nix.**

Created by Jetify (open source under the Apache 2.0 license), Devbox wraps Nix's massive catalog of **400,000+ package versions** behind a simple **`devbox.json`** file and easy commands that feel just like `npm`!

> **Important Distinction: Developer Tools vs. Running Applications**
> Devbox's main job is giving you **isolated, temporary environments for the CLI tools you use while working on a project** (`kubectl`, `kind`, `timoni`, `helm`, `gh`, `task`, `go`, `python`, `nodejs`, `terraform`).
>
> **Keep running your production applications in Docker containers or Kubernetes** just like you already do! Devbox replaces "polluting your laptop with global tools," not your production container runtime.

### Comparison: Global Install vs. Docker vs. Raw Nix vs. Devbox

| Feature | `brew` / `apt` (Global) | Docker Containers | Raw Nix (`shell.nix` / Flakes) | Devbox |
| :--- | :--- | :--- | :--- | :--- |
| **Different versions per project?** | No (one global version) | Yes | Yes | **Yes** |
| **Startup speed & RAM usage** | Instant | Slow / Heavy VM on Mac & Windows | Instant, native speed | **Instant, native speed** |
| **Config file** | None (manual README steps) | `Dockerfile` / `compose.yml` | `shell.nix` / `flake.nix` | **Simple `devbox.json`** |
| **Learning curve** | Easy | Medium | High (custom language) | **Very Easy (5 minutes)** |
| **Keeps your Zsh / Fish prompt?** | Yes | No (container `/bin/sh`) | Drops into Nix Bash by default | **Yes (uses your own shell!)** |
| **Direct access to local files & Git** | Yes | Needs volume mounts | Yes | **Yes** |

---

## 2. How Devbox Works Under the Hood (In Plain English)

When you set up Devbox inside a project folder, three things appear in that folder:

```text
my-project/
├── devbox.json    # <-- Commit to Git! Lists the tools, env vars, hooks & scripts you want
├── devbox.lock    # <-- Commit to Git! Locks exact package commits & hashes across OSes
└── .devbox/       # <-- Add to .gitignore! Local cache & symlinks to your project's tools
```

Here is what happens step by step when you run **`devbox shell`**:

1. **Reads `devbox.json` and `devbox.lock`:** Devbox checks the exact version of each tool locked for your operating system (Linux, macOS Intel/Apple Silicon, or Windows WSL2).
2. **Downloads binaries via Nix:** Behind the scenes, Nix downloads the packages into `/nix/store/` (if not already cached) and links them into your project's private **`.devbox/nix/profile/default/bin/`** folder.
3. **Starts your favorite shell with an updated `$PATH`:** Unlike `nix-shell` (which forces you into Nix's own Bash shell unless you pass `--run zsh`), **Devbox wraps Nix *packages*, not `nix-shell`**. If you use **Zsh**, Devbox opens **Zsh** and places `.devbox/nix/profile/default/bin` at the front of `$PATH`.
4. **Cleans up on `exit`:** As soon as you type `exit` (or close the terminal tab), your `$PATH` returns to normal. Nothing on your host system was touched!

> **Git Rule to Remember:**
> Always commit **`devbox.json`** and **`devbox.lock`** to Git so your teammates and CI pipelines get identical tool versions. Add **`.devbox/`** to your `.gitignore` (Devbox usually creates `.devbox/.gitignore` automatically for you!).

---

## 3. Installing Devbox

Devbox runs natively on **Linux**, **macOS**, and **Windows (inside WSL2)**.

Open your terminal and run the official installer script:

```bash
curl -fsSL https://get.jetify.com/devbox | bash
```

Confirm that Devbox is installed:

```bash
devbox version
```

**Example output:**
```text
0.13.7
```

**Do I need to install Nix first?**
**No!** If Nix is already installed on your machine, Devbox reuses it automatically. If Nix is *not* installed yet, the very first time you run `devbox shell` or `devbox add`, Devbox will politely ask permission and install Nix for you automatically.

---

## 4. Walkthrough: Running `devbox shell` in a Real Project

Let's walk through a realistic scenario so you can see exactly how Devbox feels in daily work.

Suppose you clone a Kubernetes and Crossplane repository onto your laptop. Working on this repo requires **`timoni`**, **`kind`**, **`kubectl`**, **`gh`** (GitHub CLI), **`helm`**, and **`task`**.

### Step 1: Check Your Host Machine First

Right now, `timoni` is **not** installed on your laptop:

```bash
$ timoni version
zsh: command not found: timoni
```

Normally, you might feel tempted to install `timoni` globally with Homebrew or `curl`. However:
1. You would pollute your laptop with a binary you will probably never remember to uninstall.
2. Next month, another repo might require an older or newer version of `timoni`, breaking one of your projects.

### Step 2: Start `devbox shell`

Because this repository already has a `devbox.json` file, just run **`devbox shell`**:

```bash
$ devbox shell
Info: Ensuring packages are installed.
✓ Computed the Devbox environment.
Starting a devbox shell...

# --- Output from init_hook (prints project README instructions!) ---
# Crossplane Configuration Demo
# 1. Run `task setup` to create a local Kind cluster
# 2. Run `task test` to watch and validate manifests
```

Look at what happened in one command:
1. Devbox downloaded the exact versions of every tool listed in `devbox.json`.
2. Anyone else on your team running **macOS, Linux, or Windows WSL2** gets the exact same environment.
3. Devbox automatically ran the project's startup command (`init_hook`), printing helpful `README.md` instructions right in the terminal so new contributors immediately know what to type next!

### Step 3: Verify Where Your Project Tools Live

Inside the Devbox shell, check `timoni` and see *where* it is installed:

```bash
(devbox) $ timoni version
0.21.0

(devbox) $ which timoni
/Users/mahin/demo-repo/.devbox/nix/profile/default/bin/timoni
```

Look closely at that file path: **`demo-repo/.devbox/nix/profile/default/bin/timoni`**.
- `timoni` lives **locally inside this project's `.devbox` subfolder**.
- If you open a second terminal in `other-repo/` and run `devbox shell` there, `other-repo/` gets its own `.devbox` folder and can run `timoni 0.19.0` at the exact same time with zero conflict!

### Step 4: Exit the Shell (Zero Leftovers)

Now leave the Devbox shell and test `timoni` again:

```bash
(devbox) $ exit

$ timoni version
zsh: command not found: timoni
```

Your host machine is completely clean! And try running `devbox shell` a **second time**:

```bash
$ devbox shell
Starting a devbox shell...
```

The second time, it opens **almost instantly (under half a second)** because all packages are already cached locally for this project!

---

## 5. Searching, Adding, and Removing Packages

Now let's create our own `devbox.json` from scratch and learn how to find, pin, and manage packages.

### Initializing a New Project

In any new or existing project folder, run:

```bash
mkdir my-devops-project && cd my-devops-project
devbox init
```

This creates an empty starter `devbox.json`:

```json
{
  "$schema": "https://raw.githubusercontent.com/jetify-com/devbox/0.13.7/.schema/devbox.schema.json",
  "packages": []
}
```

### Searching for Packages and Versions (`devbox search`)

Some package names are easy to guess, like `kind`, `jq`, or `kubectl`. Others are harder to guess because multiple tools share similar words.

Suppose we want to add the **Crossplane CLI** to our project. Run **`devbox search`** right in your terminal:

```bash
$ devbox search crossplane
Found 4+ results for "crossplane":

* crossplane-cli  (1.17.1, 1.16.0, 1.15.0, ...)
* upbound         (0.35.0, 0.34.0, ...)
```

Want to see the full list of versions available for `crossplane-cli`? Search its exact name:

```bash
$ devbox search crossplane-cli
Found 15+ versions for "crossplane-cli":
* crossplane-cli@1.17.1
* crossplane-cli@1.17.0
* crossplane-cli@1.16.0
* crossplane-cli@1.15.2
...
```

### Adding and Pinning Versions (`devbox add`)

You can type package names into `devbox.json` by hand, or let **`devbox add`** update `devbox.json` and `devbox.lock` for you:

```bash
# Pin an exact patch version (Best for strict team reproducibility!)
devbox add kind@0.24.0 kubectl@1.31.1 timoni@0.21.0

# Pin a major or minor version range (gets latest patch in 20.x)
devbox add nodejs@20

# Always grab the newest available version
devbox add crossplane-cli@latest
```

### Removing and Updating Packages (`devbox rm` & `devbox update`)

Added a package just to test it out and realized your project doesn't actually need it? Remove it cleanly with **`devbox rm`**:

```bash
devbox rm crossplane-cli
```

Want to upgrade packages (like `@latest` or `@20` ranges) to newer releases and refresh `devbox.lock`?

```bash
devbox update
```

### Platform-Specific Packages (Linux vs. macOS)

Occasionally, a tool only exists on Linux (for example `strace` or `iproute2`) and would fail if a teammate on macOS ran `devbox shell`. Devbox lets you restrict a package to specific platforms easily:

```bash
# Install only on Linux machines
devbox add iproute2 --platform x86_64-linux,aarch64-linux

# Or exclude macOS
devbox add gdb --exclude-platform aarch64-darwin
```

---

### Watch Out: The Dark Side of `devbox search` (And How to Fix It!)

While Devbox itself is awesome, **`devbox search` has one frustrating limitation** you should know upfront so it never wastes your time.

`devbox search` mostly looks for packages whose names **start with** your search word, instead of searching keywords or descriptions!

Look at two real-world examples where `devbox search` trips people up:

#### Example 1: Searching for Task (`task` runner)
Suppose you want to install **Task** (`taskfile.dev`). You run:

```bash
$ devbox search task
# Shows taskwarrior, tasksh, taskell... NO Taskfile!
```

Does that mean Task isn't in Devbox? **No! It IS in Devbox!** In the Nix package catalog, Task is named **`go-task`**. Because `"go-task"` starts with `"go-"`, searching `"task"` misses it completely. As soon as you search `go-task`, there it is:

```bash
$ devbox search go-task
* go-task (3.39.2, 3.38.0, 3.37.2, ...)
```

#### Example 2: Searching for Helm (`helm` CLI)
If you search `devbox search helm`, you won't see the main Kubernetes Helm CLI at the top! Why? Because its Nix package name is **`kubernetes-helm`**:

```bash
$ devbox search kubernetes-helm
* kubernetes-helm (3.16.2, 3.15.4, 3.14.4, ...)
```

> **The Best 2-Step Workflow to Find Any Package in 10 Seconds:**
> Both search tools have opposite strengths:
> - [**search.nixos.org/packages**](https://search.nixos.org/packages) is great at finding the **exact package name** from keywords or descriptions (like typing *"helm"* and seeing `kubernetes-helm`), **but** it does not list older historical versions.
> - **`devbox search <exact-name>`** (or [**nixhub.io**](https://www.nixhub.io/)) is bad at guessing names, **but** great at listing **every historical version** you can pin!
>
> **Combine them:** Look up tricky names on `search.nixos.org`, then run `devbox search <exact-name>` in your terminal to pick your version and run `devbox add`!

#### Handy Table of Common Tricky Package Names

| Tool You Want (Command) | Package Name to Use in `devbox add` |
| :--- | :--- |
| **Helm** (`helm`) | `kubernetes-helm` |
| **Taskfile** (`task`) | `go-task` |
| **GitHub CLI** (`gh`) | `gh` |
| **Crossplane CLI** (`crossplane`) | `crossplane-cli` |
| **AWS CLI v2** (`aws`) | `awscli2` |
| **Google Cloud SDK** (`gcloud`) | `google-cloud-sdk` |
| **YAML Processor** (`yq`) | `yq-go` |
| **Docker Compose** (`docker-compose`) | `docker-compose` |

---

## 6. Deep Dive Into `devbox.json`: `env`, `init_hook`, and Daily Workflow

Let's look at a complete, real-world `devbox.json` file and understand every section inside it:

```json
{
  "$schema": "https://raw.githubusercontent.com/jetify-com/devbox/0.13.7/.schema/devbox.schema.json",
  "packages": [
    "kind@0.24.0",
    "gh@2.58.0",
    "kubectl@1.31.1",
    "timoni@0.21.0",
    "kubernetes-helm@3.16.2",
    "go-task@3.39.2",
    "jq@1.7.1"
  ],
  "env": {
    "KUBECONFIG": "$PWD/.kube/config",
    "APP_ENV": "local-dev"
  },
  "shell": {
    "init_hook": [
      "mkdir -p .kube",
      "cat README.md"
    ],
    "scripts": {
      "cluster-up": [
        "task setup"
      ],
      "test": [
        "task test"
      ],
      "destroy": [
        "kind delete cluster"
      ]
    }
  }
}
```

### 1. `"env"` (Project-Scoped Environment Variables)
Any variable you add under `"env"` is automatically exported when you enter `devbox shell` (or run `devbox run`), and unset when you leave!
- Notice `"KUBECONFIG": "$PWD/.kube/config"`: Devbox supports `$PWD` so your local Kind test cluster writes its kubeconfig inside the project folder instead of overwriting your personal `~/.kube/config`!
- Need secret variables from a local `.env` file that isn't committed to Git? Start your shell with:
  ```bash
  devbox shell --env-file .env
  ```

### 2. `"shell.init_hook"` (Automatic Onboarding Commands)
`init_hook` runs every time `devbox shell` starts. Keeping a command like `cat README.md` (or `glow README.md` for pretty Markdown colors!) inside `init_hook` creates an amazing onboarding experience:
1. A developer clones the repo, opens VS Code on one side of the screen, and runs `devbox shell` in the terminal on the other side.
2. `init_hook` prints the project's `README.md` checklist right in front of them.
3. They run `task setup` to spin up a local `kind` Kubernetes cluster and install Crossplane or Helm charts.
4. They start a background test watcher (`task test-watch`) so every time they edit a file in VS Code, tests re-run automatically in seconds!

### 3. Impure Mode (Default) vs. Pure Mode (`--pure`)
- **Default (`devbox shell`):** Lets you access both your `devbox.json` tools **and** convenient host tools like `git`, `ssh`, `docker`, `code`, and `vim`. Best for 95% of daily coding.
- **Pure Mode (`devbox shell --pure`):** Hides almost everything installed on your laptop so **only** the packages explicitly listed in `devbox.json` exist in `$PATH`. Run `devbox shell --pure` before opening a Pull Request to verify you didn't forget to add a dependency like `jq` or `curl` to `devbox.json`!

### 4. Small Workflow Quirk: Isolated Command History
Because `devbox shell` isolates each project environment from your host machine and from other Devbox projects, **command history is not shared back to your host shell**.

What does that mean in practice?
- Suppose you type a long `kubectl` command inside Project A's `devbox shell` and then `exit`.
- Back in your normal macOS/Linux Zsh terminal (or inside Project B's `devbox shell`), Zsh autosuggestions and Up-arrow history won't show that command.

In principle, isolation is good, though if you rely heavily on global Zsh autosuggestions across projects, it feels like a minor annoyance. *(Easy workaround: Use `devbox generate direnv` in Section 9 below so Devbox loads packages straight into your main Zsh session while keeping your normal Zsh history!)*

---

## 7. Automating Scripts & CI/CD Pipelines (`devbox run` + GitHub Actions)

Interactive `devbox shell` sessions are built for humans typing in a terminal. **In CI/CD pipelines (GitHub Actions, GitLab CI, Jenkins)**, there is no human typing commands interactively.

You want a single command that:
1. Starts the Devbox environment with all pinned tools,
2. Runs your build, lint, or test commands, and
3. Exits automatically with the right exit code.

That is what **`shell.scripts`** and **`devbox run`** are built for!

### Running Scripts Locally (Even Outside `devbox shell`!)

Look at the `"scripts"` section in our `devbox.json`:

```json
    "scripts": {
      "cluster-up": ["task setup"],
      "test": ["task test"],
      "destroy": ["kind delete cluster"]
    }
```

Each key (`"cluster-up"`, `"test"`, `"destroy"`) maps to a single command string or an array of commands executed in order.

From your normal laptop terminal (**outside** `devbox shell`, where neither `task` nor `kind` is installed!):

```bash
# 1. List all available scripts defined in devbox.json
$ devbox run --list
* cluster-up
* destroy
* test

# 2. Run the "destroy" script in one shot!
$ devbox run destroy
Deleting cluster "kind" ...
Deleted nodes: ["kind-control-plane"]
```

Devbox spun up the environment, ran `kind delete cluster` using the exact `kind@0.24.0` binary from `devbox.json`, and closed the session automatically!

You can also run **any arbitrary one-off command** inside Devbox without defining a named script first by putting `--` before the command:

```bash
devbox run -- kubectl version --client
```

### Replacing Messy CI/CD Pipelines With GitHub Actions + Devbox

Think about how most teams set up GitHub Actions today:
- **Option A:** Write 70 lines of `actions/setup-node`, `azure/setup-kubectl`, `azure/setup-helm`, and `curl | bash` steps in `.github/workflows/ci.yml` (and watch CI slowly drift out of sync with the versions developers use locally!).
- **Option B:** Maintain a giant custom Docker "uber-image" with 20 CLI tools baked in, which someone has to rebuild and push every time a tool updates.

With Devbox, your CI workflow simply installs Devbox and runs **`devbox run test`**!

```yaml
# .github/workflows/ci.yml
name: CI

on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Install Devbox and cache packages
        uses: jetify-com/devbox-install-action@v0.11.0
        with:
          enable-cache: true

      - name: Create local cluster and run tests
        run: |
          devbox run cluster-up
          devbox run test
```

Notice why this is so clean:
- **Zero version drift:** Upgrade `kubectl` once in `devbox.json`, and both every teammate's laptop and GitHub Actions upgrade on the exact same commit.
- **`enable-cache: true`:** Caches your Nix packages between GitHub Actions runs so CI jobs start in seconds!

---

## 8. Running Local Databases & Services Without Docker (`devbox services`)

Even though production apps belong in containers, sometimes during local coding you just want a lightweight **PostgreSQL**, **Redis**, or **NGINX** instance running locally without starting Docker Desktop.

Devbox includes built-in plugins and a process manager (`process-compose`) for popular services!

```bash
# 1. Add PostgreSQL and Redis to devbox.json
devbox add postgresql@16 redis@7

# 2. Initialize the local Postgres database directory (one-time step)
devbox run -- initdb

# 3. Start all project services in the background!
devbox services up -b
```

Manage your local services anytime with simple commands:

```bash
# Check status and ports of running services
devbox services ls

# Open interactive TUI dashboard to view live service logs
devbox services attach

# Restart a specific service
devbox services restart postgresql

# Stop all background services cleanly
devbox services stop
```

All database files live locally inside `.devbox/virtenv/` inside your project folder, so two projects can run Postgres 14 and Postgres 16 without clashing!

---

## 9. Using Devbox With Devcontainers, Docker, `direnv`, and Global Tools

Not everyone on a team likes working the exact same way:
- You might prefer a local terminal shell (`devbox shell` or `direnv`).
- Teammate B might work remotely inside **GitHub Codespaces** or **Loft DevPod**.
- Teammate C might prefer **VS Code Dev Containers** or running tools inside a **Docker container**.

Devbox supports **all of them** from the exact same `devbox.json` file using **`devbox generate`**!

Check everything Devbox can generate:

```bash
devbox generate --help
```

### 1. Devcontainers for GitHub Codespaces, VS Code & DevPod
```bash
devbox generate devcontainer
```
Creates `.devcontainer/devcontainer.json` and `.devcontainer/Dockerfile`. Open the repo in **GitHub Codespaces**, **VS Code Dev Containers**, or **Loft DevPod**, and your cloud workspace boots up with every tool from `devbox.json` pre-installed!

### 2. Standalone `Dockerfile`
```bash
devbox generate dockerfile
```
Generates a production-ready `Dockerfile` in your project root that installs all packages, environment variables, and scripts defined in `devbox.json`. Build it like any normal image:
```bash
docker build -t my-project-tools .
```

### 3. Auto-Load on `cd` With `direnv` (Zero Typing + Shared History!)
If you have [`direnv`](https://direnv.net/) installed and hooked into your `.zshrc` or `.bashrc`, run:
```bash
devbox generate direnv
```
Devbox creates `.envrc` for you. Now:
- Whenever you **`cd` into the project folder**, your Devbox tools and `"env"` variables load **automatically** with zero commands to type!
- Because you stay inside your main Zsh/Bash session instead of opening a subshell, **your global Zsh command history and autosuggestions keep working seamlessly!**
- Whenever you **`cd` out of the folder**, everything unloads cleanly.

### 4. Auto-Generated Project Documentation (`readme`)
```bash
devbox generate readme --save
```
Generates clean Markdown documentation listing all packages and scripts in `devbox.json` so your repo README never goes out of date.

### 5. Bonus: `devbox global` (Replace Homebrew / `apt` for Favorite CLIs)
Want personal everyday tools (`ripgrep`, `bat`, `fzf`, `lazygit`, `htop`) available everywhere on your laptop, and synced easily to any new laptop?

```bash
# Install favorite tools into your user-wide Devbox global profile
devbox global add ripgrep bat fzf lazygit

# Activate global tools in your shell (~/.zshrc or ~/.bashrc)
eval "$(devbox global shellenv)"

# View where your global devbox.json lives (easy to back up in dotfiles!)
devbox global path
```

---

## 10. Freeing Up Disk Space (Garbage Collection)

Because Devbox (via Nix) caches every package version inside `/nix/store` so shells open instantly, months of trying out dozens of projects can eventually use several gigabytes of disk space.

Whenever you want to clean up unused packages and reclaim disk space, run the Nix store garbage collector:

```bash
devbox run -- nix-store --gc
```
*(Or if `nix` is directly in your `$PATH`, run `nix-collect-garbage -d`.)*

**Is this safe?** 100% safe! It never deletes your `devbox.json` or source code. It simply clears old cached binaries from `/nix/store`. Next time you run `devbox shell` inside an active project, Devbox ensures that project's tools stay intact or re-downloads anything missing.

---

## 12. Quick Reference Cheat Sheet

Bookmark this table for daily work:

| Goal | Command |
| :--- | :--- |
| **Install Devbox CLI** | `curl -fsSL https://get.jetify.com/devbox \| bash` |
| **Create `devbox.json` in current folder** | `devbox init` |
| **Search package versions** | `devbox search crossplane-cli` |
| **Add pinned packages to project** | `devbox add kind@0.24.0 kubectl@1.31.1` |
| **Add Linux-only package** | `devbox add iproute2 --platform x86_64-linux,aarch64-linux` |
| **Remove a package** | `devbox rm crossplane-cli` |
| **Update packages & lockfile** | `devbox update` |
| **Start isolated project shell (keeps Zsh/Bash)** | `devbox shell` |
| **Start shell and load local `.env` file** | `devbox shell --env-file .env` |
| **Start strict pure shell (hide host tools)** | `devbox shell --pure` |
| **List all scripts in `devbox.json`** | `devbox run --list` |
| **Run a project script & exit (great for CI/CD)** | `devbox run test` |
| **Run any one-off command inside Devbox** | `devbox run -- timoni version` |
| **Start background services (Postgres, Redis)** | `devbox services up -b` |
| **Stop background services** | `devbox services stop` |
| **Generate `.devcontainer` (Codespaces / DevPod)** | `devbox generate devcontainer` |
| **Generate `Dockerfile` from `devbox.json`** | `devbox generate dockerfile` |
| **Auto-load environment on `cd` (`direnv`)** | `devbox generate direnv` |
| **Install a personal tool globally** | `devbox global add ripgrep bat` |
| **Free up disk space (garbage collector)** | `devbox run -- nix-store --gc` |

---

## Further Reading & Resources

- [Jetify Devbox Official Documentation](https://www.jetify.com/docs/devbox/)
- [Taskfile Complete Guide: A Simpler, Modern Replacement for Makefile](/posts/2026-12-22-taskfile)
- [NixOS Package Search (`search.nixos.org`)](https://search.nixos.org/packages)
- [Nixhub.io: Search Exact Package Names & Historical Versions](https://www.nixhub.io/)
- [Video: Nix for Everyone - Unleash Devbox for Simplified Development (DevOps Toolkit)](https://www.youtube.com/results?search_query=Nix+for+Everyone+Unleash+Devbox+for+Simplified+Development)
- [Nix Shell Complete Guide: Temporary Tools & `shell.nix` Explained](/posts/2026-12-22-nix-shell-guide)
- [Nix Flakes Complete Guide: `flake.lock` & Flakes vs. `nix-shell`](/posts/2026-12-23-nix-flakes-guide)
- [Nix Package Building Shells Explained (`nix-shell` & Flakes)](/posts/2026-12-23-nix-package-building-shells-guide)
