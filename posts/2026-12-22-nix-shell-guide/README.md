---
title: "Nix Shell Complete Guide: Temporary Tools and Reproducible Dev Environments Explained Simply"
description: "A simple, beginner friendly guide to nix-shell, learn how to try CLI tools without installing them globally, use Bash with Nix, create shareable project environments with shell.nix, lock exact package versions, automate setup with direnv, and understand nix-shell vs. nix develop."
date: 2026-12-22
tags:
  - Nix
  - nix-shell
  - Bash
  - Linux
  - Local Development
  - DevOps
  - Developer Experience
  - Reproducibility
draft: false
---

Every developer and DevOps engineer eventually runs into the same three headaches on their laptop:

1. **One-time tool clutter:** You need a tool like `jq`, `ffmpeg`, or `nmap` for five minutes, so you install it globally and six months later your laptop is packed with dozens of forgotten tools.

2. **Version clashes between projects:** Project A needs **Node.js 18** and **Terraform 1.5**, while Project B needs **Node.js 22** and **Terraform 1.9**. Installing one breaks the other.

3. **"It works on my machine":** Your code or deploy script runs fine on your Ubuntu laptop, but fails on your teammate's MacBook because they have a slightly older CLI tool installed.

**`nix-shell`** solves all three problems without needing heavy Virtual Machines or Docker containers.

Here is the simplest way to picture it: **`nix-shell` creates a temporary "bubble" inside your terminal.** You tell it which tools you want, step inside the bubble, do your work, and when you type `exit`, every tool vanishes from your terminal—leaving your main system completely clean and untouched.

> **Key Takeaway:** Docker is great for packaging and running *servers and databases* (like PostgreSQL or NGINX). `nix-shell` is built for *developer tools and CLIs* (`kubectl`, `go`, `python`, `terraform`, `awscli`, `helm`) where you want native speed and direct access to your files, Git config, and code editor.

---

## 1. How `nix-shell` Works Under the Hood

When you install Python or Node with a normal package manager like `apt`, it puts files into shared system folders like `/usr/bin/python3`. Because only **one** file can live at `/usr/bin/python3` at a time, installing a new version overwrites the old one.

Nix does something much smarter:

1. **Every package gets its own private folder** inside `/nix/store/` with a unique fingerprint (hash) in its name for example:
   - `/nix/store/8x9a1...-nodejs-18.20.4/bin/node`
   - `/nix/store/4f2c7...-nodejs-22.11.0/bin/node`
   Because they live in separate folders, **ten different versions of the same tool can sit peacefully side by side** on your hard drive without ever fighting each other.

2. **Entering `nix-shell` simply updates `$PATH` for that one terminal window.** When you ask `nix-shell` for Node 22, Nix downloads it into `/nix/store` (if you don't already have it) and temporarily places that folder at the front of your terminal's `$PATH`.
    ```bash
    # Check your current $PATH
    echo "$PATH" | tr ':' '\n'
    # Output might look like this:
    /nix/store/4f2c7...-nodejs-22.11.0/bin/
    ...
    ...
    ```
3. **Exiting restores your old `$PATH`.** When you type `exit` (or press `Ctrl+D`), that temporary terminal closes. Your normal terminal still has its original `$PATH`, so it acts as if Node 22 was never installed.


---

## 2. Installing Nix

Before using `nix-shell`, you need to install Nix on your system.

Nix provides installation options for Linux, macOS, and Windows (through WSL2).

Follow the official installation guide to choose the correct installation method for your operating system.

> **Reference:** [Nix Installation Guide](https://nix.dev/install-nix?utm_source=chatgpt.com)

### Verify the Installation

After installation, open a new terminal and run:

```
nix --version
```

If Nix is installed correctly, you will see its version.

**Example output:**

```
nix (Nix) 2.x.x
```

> **Where Do Package Names Come From?** Nix has the largest package repository in the world (**Nixpkgs**, with over **100,000+ packages**). Anytime you want to look up the exact name of a tool, search [**search.nixos.org/packages**](https://search.nixos.org/packages) or [**www.nixhub.io**](https://www.nixhub.io/).

---

## 3. Try Any Tool Instantly With `nix-shell -p`

The fastest way to use `nix-shell` requires **zero config files**. Use the `-p` flag (short for **packages**) to spin up a temporary shell with any tool you want.

### Example 1: Try One Tool (`jq`) and Exit

Suppose `jq` is not installed on your laptop:

```bash
# 1. Right now, jq is NOT on your laptop
jq --version
# bash: jq: command not found

# 2. Ask nix-shell for a temporary shell with jq
nix-shell -p jq
```

The first time you run this, Nix downloads `jq` in a couple of seconds and drops you into a `[nix-shell]` prompt:

```bash
# 3. Inside nix-shell, jq works!
[nix-shell:~]$ jq --version
jq-1.7.1

# Look where jq actually lives:
[nix-shell:~]$ which jq
/nix/store/7r6k2v9...-jq-1.7.1-bin/bin/jq

# 4. Leave the temporary bubble
[nix-shell:~]$ exit

# 5. Back in your normal terminal, jq is gone again!
jq --version
# bash: jq: command not found
```

Try running `nix-shell -p jq` a **second time** notice it opens **instantly** (under a tenth of a second) because `jq` is already cached safely inside `/nix/store`!

### Example 2: Load Multiple Tools Together

Just list as many package names as you need after `-p`, separated by spaces:

```bash
nix-shell -p kubectl kubernetes-helm jq ripgrep curl
```

Now your terminal has `kubectl`, `helm`, `jq`, `rg` (ripgrep), and `curl` ready to use together.

### Example 3: Run One Command and Exit Immediately (`--run`)

You don't even have to enter the interactive shell manually. Pass `--run "..."` to download the tool, run a single command, and drop right back to your normal terminal automatically:

```bash
nix-shell -p cowsay --run "cowsay 'Hello from Nix'"
```

```text
 _________________
< Hello from Nix! >
 -----------------
        \   ^__^
         \  (oo)\_______
            (__)\       )\/\
                ||----w |
                ||     ||
```

This is awesome for quick tasks like formatting JSON, testing a network port, or converting a video without installing anything:

```bash
# Pretty-print an API response using jq and httpie, then exit right away
nix-shell -p httpie jq --run "http -b https://api.github.com/zen | jq -R ."
```

### Example 4: Python (or Node / Ruby) With Extra Libraries

Need Python plus `requests` and `rich` for a quick test? Wrap the expression in quotes so `nix-shell` bundles Python and those libraries together:

```bash
nix-shell -p 'python3.withPackages (ps: [ ps.requests ps.rich ])'
```

Inside that shell, `python3 -c "import requests, rich; print('Ready!')"` works immediately—no `pip install` or virtual environment required!

---

## 4. Impure vs. Pure Shells (**`--pure`**)

By default, `nix-shell` runs in **impure mode**. This is usually the best choice for everyday development because you can use both Nix packages and your existing system tools.

#### Impure Mode (Default)

**Command:**
```
nix-shell -p nodejs_22
```

**What can you access?**
- Nix packages you requested, such as Node.js 22.
- Tools already installed on your system, such as `git`, `vim`, `docker`, and `code`.
- Most of your existing environment variables.

**Best used for:** Everyday development, where you want to use Nix packages without losing access to your existing tools.

#### Pure Mode

**Command:**
```
nix-shell --pure -p nodejs_22
```

**What can you access?**
- Nix packages you explicitly requested.
- A limited set of environment variables and system paths.
- Your globally installed tools are generally not available unless you add them to the shell.

**Best used for:** Testing projects and CI pipelines to check whether all required tools are properly defined.

> **Key Difference:** Impure mode uses your existing system environment along with Nix packages. Pure mode provides a cleaner environment with fewer dependencies on your system.

**Note:** Pure mode does not provide complete isolation like Docker. It mainly controls environment variables and the executable search path (`PATH`).

### **Seeing&#x20;**`--pure`**&#x20;in Action**

Imagine Git is already installed on your laptop, but you start a pure shell with only Node.js 22:

```
nix-shell --pure -p nodejs_22
```

Inside this shell:

- `node --version` works because Node.js is provided by Nix.
- `git --version` returns `command not found` because Git was not included in the shell.

This happens even though Git is installed on your laptop.

> **Why is&#x20;**`--pure`**&#x20;useful?**

Suppose you create a setup guide or CI script that works perfectly on your machine. However, when a teammate runs it, they get errors because tools like `unzip` or `jq` are missing.

Using `nix-shell --pure` helps catch these missing dependencies before sharing your project.

### Handy Tip: Keeping Environment Variables (**`--keep`**)

Sometimes you want a pure shell but still need a specific environment variable from your system.

You can use `--keep` to pass that variable into the shell.

**Example:**
```
nix-shell --pure --keep AWS_PROFILE -p awscli2
```

This command:
- Starts a pure shell.
- Makes `awscli2` available.
- Keeps the `AWS_PROFILE` environment variable from your host system.

This is useful when you need specific settings from your normal environment without bringing in everything.

---

## 5. Project Environments With `shell.nix`

Typing `nix-shell -p go_1_23 kubectl kubernetes-helm ...` every morning gets tiring fast—and your teammates won't know which flags to type either.

Instead, create a file named **`shell.nix`** in the root of your project repository and commit it to Git. Now anyone on your team can clone the repo, type **`nix-shell`** (with zero arguments!), and instantly get the exact same environment.

### Your First Minimal `shell.nix`

Create a new folder, add a `shell.nix` file, and look at how short it is:

```nix
# shell.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  packages = with pkgs; [
    nodejs_22
    jq
    ripgrep
  ];
}
```

Don't worry if you have never seen the Nix language before, here is what those few lines mean in plain English:

1. **`{ pkgs ? import <nixpkgs> {} }:`** — *"Load the Nixpkgs package catalog and call it `pkgs`."*
2. **`pkgs.mkShell { ... }`** — *"Create a shell environment with the settings inside these curly braces."*
3. **`packages = with pkgs; [ ... ];`** — *"Install these tools inside the shell."* (`with pkgs;` just saves you from typing `pkgs.nodejs_22`, `pkgs.jq`, `pkgs.ripgrep` over and over.)
   - *Note:* In older blog posts, you might see `buildInputs = [ ... ];` or `nativeBuildInputs = [ ... ];` instead of `packages = [ ... ];`. Inside `mkShell`, they all do the same job, `packages` is simply the cleanest, easiest-to-read modern name!

Now run `nix-shell` in that directory:

```bash
nix-shell
```

Nix automatically spots `shell.nix` in the current folder and drops you into a shell with Node 22, `jq`, and `ripgrep` ready to go!

### Adding Environment Variables in `shell.nix`

Any custom key-value pair you write inside `mkShell` is **automatically exported as an environment variable** inside the shell:

```nix
# shell.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  packages = with pkgs; [ kubectl ];

  APP_ENV = "local-dev";
  KUBECONFIG = "${toString ./.}/.kube/config";
}
```

```bash
nix-shell
[nix-shell:~/project]$ echo "$APP_ENV"
local-dev
```

---

### Init Hook (`shellHook`) in `shell.nix`

If you have used tools like Devbox (`init_hook`), Nix's built-in equivalent is **`shellHook`**.

Whatever Bash commands you put inside `shellHook = '' ... '';` run **automatically every single time `nix-shell` starts**. It is perfect for creating local folders, loading `.env` files, or printing a startup message:

```nix
# shell.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  packages = with pkgs; [
    nodejs_22
    jq
  ];

  # Runs automatically on startup when you enter nix-shell
  shellHook = ''
    mkdir -p ./logs
    [ -f .env ] && set -a && source .env && set +a

    echo "==================================="
    echo " Dev Shell Ready!"
    echo " Node version: $(node --version)"
    echo "==================================="
  '';
}
```

When you run `nix-shell`, the init hook runs immediately before giving you the prompt:

```text
$ nix-shell
===================================
 Dev Shell Ready!
 Node version: v22.11.0
===================================
[nix-shell:~/project]$
```

---

### Custom Scripts (`writeShellScriptBin`) in `shell.nix`

Just like the `"scripts"` section in `package.json` or `devbox.json`, you can create **custom shortcut commands** directly inside `shell.nix` using **`pkgs.writeShellScriptBin`**.

Nix turns each script into a real command inside your `$PATH` while `nix-shell` is open—and removes it cleanly as soon as you `exit`:

```nix
# shell.nix
{ pkgs ? import <nixpkgs> {} }:

let
  # Script 1: "check-cluster" command
  checkCluster = pkgs.writeShellScriptBin "check-cluster" ''
    echo "Checking Kubernetes nodes and non-running pods..."
    kubectl get nodes
    kubectl get pods -A --field-selector=status.phase!=Running
  '';

  # Script 2: "fmt-json" command (accepts file argument $1)
  formatJson = pkgs.writeShellScriptBin "fmt-json" ''
    jq . "$1"
  '';
in
pkgs.mkShell {
  packages = with pkgs; [
    kubectl
    jq
    checkCluster   # <- Makes `check-cluster` available in terminal
    formatJson     # <- Makes `fmt-json` available in terminal
  ];
}
```

You can run those custom scripts in two ways:

```bash
# Way 1: Inside nix-shell, type the script name like any normal command
nix-shell
[nix-shell:~/project]$ check-cluster
[nix-shell:~/project]$ fmt-json config.json

# Way 2: Run a custom script in one shot and exit right away (great for CI!)
nix-shell --run "check-cluster"
```

---

### Complete `shell.nix` Walkthrough

Here is a practical all-in-one `shell.nix` example that combines packages, `shellHook`, environment variables, and two super useful `mkShell` features you will see in real projects: **`inputsFrom`** and **`pkgs.lib.makeLibraryPath`**.

```nix
# shell.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  packages = [ pkgs.nodejs pkgs.python3 ];

  inputsFrom = [ pkgs.bat ];

  shellHook = ''
    echo "welcome to the shell!"
  '';

  test = "AAAAAA";
  ENVVAR = "testtt";

  LD_LIBRARY_PATH =
    "${pkgs.lib.makeLibraryPath [ pkgs.ncurses ]}";

  RUST_BACKTRACE = 1;
}
```

#### What Each New Line Does

- **`packages = [ pkgs.nodejs pkgs.python3 ];`**
  Installs Node.js and Python 3 into the shell. Writing `pkgs.nodejs` directly works the exact same way as `with pkgs; [ nodejs ]`.
- **`inputsFrom = [ pkgs.bat ];`**
  Pulls in all the **build dependencies** of an existing Nix package (`pkgs.bat`), without installing `bat` itself. Because `bat` is written in Rust, Nix automatically brings the Rust compiler (`rustc`) and `cargo` into your shell! This is great when you want to build or contribute to an open-source tool without looking up every compiler and library it needs.
- **`shellHook`**
  Prints `welcome to the shell!` automatically as soon as `nix-shell` starts.
- **`test`, `ENVVAR`, and `RUST_BACKTRACE`**
  Exports custom string and numeric variables directly into your shell environment (`echo "$test"`, `echo "$ENVVAR"`, `echo "$RUST_BACKTRACE"`).
- **`LD_LIBRARY_PATH = "${pkgs.lib.makeLibraryPath [ pkgs.ncurses ]}";`**
  Because Nix keeps libraries inside `/nix/store/` instead of `/usr/lib`, dynamically linked C libraries (like `ncurses`, `openssl`, or `zlib`) are not on a global library path by default. `pkgs.lib.makeLibraryPath` converts a list of Nix packages into a colon-separated `/nix/store/.../lib` path string so compiled programs, Rust crates, or Python wheels can find shared `.so` libraries at runtime.

#### Testing It in Your Terminal

Create a test folder, save the file above as `shell.nix`, and run `nix-shell`:

```bash
[user@host ~/test]$ touch shell.nix
[user@host ~/test]$ nvim shell.nix

[user@host ~/test]$ nix-shell
welcome to the shell!

# Provided by `packages`
[nix-shell:~/test]$ node --version
v20.15.1

[nix-shell:~/test]$ python --version
Python 3.12.4

# Pulled in automatically as a build dependency of `pkgs.bat` via `inputsFrom`!
[nix-shell:~/test]$ rustc --version
rustc 1.80.1 (3f5fd8dd4 2024-08-06)

# Exit the temporary shell: your host system stays completely clean
[nix-shell:~/test]$ exit
[user@host ~/test]$ node --version
command not found
```

---

## 6. Pinning Exact Versions (True Reproducibility)

There is one important catch with `<nixpkgs>` in the example above:

`<nixpkgs>` points to whatever version of the Nix package catalog was downloaded onto **each person's laptop**. If you installed Nix in January and your teammate installed Nix in December, `<nixpkgs>` on your laptop might install Node `22.2.0` while theirs installs Node `22.11.0`.

To guarantee **every laptop and CI runner gets the exact same version down to the byte**, **pin** `nixpkgs` to a specific Git commit snapshot using `fetchTarball`:

```nix
# shell.nix (Pinned for 100% identical versions everywhere!)
let
  # Snapshot of nixos-24.11 from GitHub
  nixpkgsCommit = "55d15ad12a74eb7d4646254e13638ad0c4128776";
  pkgs = import (fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/${nixpkgsCommit}.tar.gz";
    sha256 = "12852k92582cn2m2df1c0q1vch8kbk782h9k29357k2c9f1q02a1"; # Optional but recommended!
  }) {};
in
pkgs.mkShell {
  packages = with pkgs; [
    go_1_23
    golangci-lint
    jq
  ];
}
```

### How to Get the `sha256` Hash Easily

You don't have to guess the `sha256` string! Run `nix-prefetch-url --unpack` with your GitHub archive URL and Nix will print the exact hash for you:

```bash
nix-prefetch-url --unpack https://github.com/NixOS/nixpkgs/archive/55d15ad12a74eb7d4646254e13638ad0c4128776.tar.gz
```

> **Pro Tip — Need One Specific Old Tool Version (e.g., Terraform `1.5.7` or Node `18.16.0`)?**
> Visit [**Nixhub.io**](https://www.nixhub.io/), type the tool name and exact version you need, and it will give you the exact `nixpkgs` commit hash that contains that version! You can even import two different `nixpkgs` commits in the same `shell.nix` if you need a brand-new `kubectl` alongside an older `python`.

---

## 7. How `nix-shell` Uses Bash as Its Shell

Whenever you spin up `nix-shell`, your prompt changes to `[nix-shell:~]$` even if your normal terminal uses **Zsh** or **Fish**.

That happens because Nix's internal setup scripts and `shellHook` are written in **Bash**. Instead of modifying your current terminal, `nix-shell` starts a **temporary child GNU Bash 5+ shell** from `/nix/store` on top of your session, and closes it cleanly when you type `exit`.

### 4 Quick Things to Know About Nix's Bash

1. **It runs Nix's own Bash, not `/bin/bash`:** Inside `nix-shell`, run `echo "$BASH"` and you will see `/nix/store/...-bash-interactive-5.x/bin/bash` (a nice bonus on macOS, where `/bin/bash` is stuck on old Bash 3.2).
2. **Check if you are already inside Nix:** Nix sets `IN_NIX_SHELL=impure` (or `pure`). Check `echo "$IN_NIX_SHELL"` anytime so you don't accidentally nest one `nix-shell` inside another.
3. **Why `~/.bashrc` is skipped:** `nix-shell` launches Bash with a clean temporary startup file so random `~/.bashrc` plugins cannot break builds. If you want your own aliases or custom prompt (`PS1`), add `[ -f ~/.bashrc ] && source ~/.bashrc` inside `shellHook`, and include `bashInteractive` in `packages` if arrow-key history or Tab completion is missing.
4. **Prefer Zsh or Fish instead of Bash?** Run `nix-shell -p jq --run zsh` for a quick session, or use **`direnv`** (Section 8 below) to load tools directly into your current shell.

### Bonus: Self-Installing Bash Scripts (`#!nix-shell`)

Put these two lines at the top of any `.sh` file (`chmod +x script.sh`) and Nix will automatically download missing tools before Bash runs the script:

```bash
#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq

curl -s https://api.github.com/repos/NixOS/nix/releases/latest | jq -r '.tag_name'
```

*(Tip: For normal Bash scripts inside a Nix project, always start with `#!/usr/bin/env bash` instead of `#!/bin/bash` so your script uses Nix's Bash from `$PATH`.)*

---

## 8. Auto-Load `shell.nix` With `direnv` (Zero Typing!)

After using `shell.nix` for a few days, you might notice two small annoyances:

1. You have to remember to type `nix-shell` every time you `cd` into your project folder.
2. `nix-shell` opens a **Bash** subshell by default so if you normally use **Zsh** (like on macOS / Oh My Zsh) or **Fish**, your custom shell prompt and aliases temporarily switch to plain Bash.

Combining **`direnv`** with `shell.nix` fixes **both** problems!

### 3-Step Setup With `direnv`

1. **Install `direnv`** (and optionally `nix-direnv` for super-fast caching) using your system package manager or Nix (`nix-env -iA nixpkgs.direnv` / `brew install direnv`).
2. **Hook `direnv` into your shell** by adding one line to the bottom of your shell config file, then restart your terminal:
   - **Bash (`~/.bashrc`):** `eval "$(direnv hook bash)"`
   - **Zsh (`~/.zshrc`):** `eval "$(direnv hook zsh)"`
3. **Create a `.envrc` file** right next to `shell.nix` inside your project folder:

```bash
echo "use nix" > .envrc
direnv allow
```

That's it! From now on:
- Whenever you **`cd` into the project folder**, `direnv` automatically loads every tool and environment variable from `shell.nix` **right inside your existing Zsh/Bash/Fish prompt**.
- Whenever you **`cd` out of the folder**, `direnv` automatically unloads them!

---

## 9. `nix-shell` vs. `nix shell` vs. `nix develop` (Clearing Up the Confusion)

When reading modern Nix tutorials or GitHub READMEs, you will see **three very similar commands** sometimes with a hyphen (`-`) and sometimes with a space (` `). This confuses almost every beginner!

Here is why both exist: Nix introduced a newer, modernized command-line style (paired with **Nix Flakes**, which uses a `flake.nix` + `flake.lock` file instead of `shell.nix`) that split the two jobs of classic `nix-shell` into two separate commands:

| Classic Command *(Works Everywhere Out of the Box)* | Newer Flakes Command *(Requires `nix-command` + `flakes` Enabled)* | Job It Performs |
| :--- | :--- | :--- |
| **`nix-shell -p jq curl`** *(with hyphen)* | **`nix shell nixpkgs#jq nixpkgs#curl`** *(with space)* | **Quick temporary CLI tools:** Adds binaries to `$PATH` with zero files needed |
| **`nix-shell`** *(reads `shell.nix`)* | **`nix develop`** *(reads `flake.nix` + `flake.lock`)* | **Full project dev environment:** Loads tools, env vars, and `shellHook` from your repo |

> **Which One Should You Learn First?**
> Start with classic **`nix-shell`** and **`shell.nix`**! Every Nix installation supports it out of the box with zero extra flags, `shell.nix` is shorter to write, and even projects that use `flake.nix` can still use the exact same `pkgs.mkShell { ... }` block inside them.

### What a `flake.nix` Dev Shell Looks Like (So You Recognize It)

If you clone an open-source repo that has a `flake.nix` instead of `shell.nix` (or if you installed Nix via the Determinate installer, which enables Flakes automatically), notice that the `mkShell` block inside is identical to what you already learned:

```nix
# flake.nix
{
  description = "Simple reproducible dev shell";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux"; # Or "aarch64-darwin" on Apple Silicon Mac
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          nodejs_22
          jq
        ];
      };
    };
}
```

You enter it by running `nix develop` (and if you use `direnv`, just put `use flake` instead of `use nix` inside `.envrc`!).

---

## 10. Cleaning Up Disk Space (`/nix/store` Garbage Collection)

Earlier we saw that when you `exit` a `nix-shell`, the tools disappear from your `$PATH`, **but stay cached inside `/nix/store`** so the next time you enter that shell it starts instantly without re-downloading anything.

Over months of trying out dozens of tools, `/nix/store` can grow to several gigabytes. Whenever you want to free up disk space, run Nix's built-in **garbage collector**:

```bash
# Delete all unused packages from /nix/store that aren't currently running or pinned
nix-collect-garbage -d
```

Want to save even more space without deleting active packages? Ask Nix to scan `/nix/store` and replace duplicate files across packages with hard links:

```bash
nix-store --optimise
```

> **Is `nix-collect-garbage -d` Safe?** Completely safe! It never breaks your system or deletes your project's `shell.nix` file. The next time you enter a `shell.nix` whose packages were cleaned up, Nix simply downloads them fresh again.

---

## 11. Quick Reference Cheat Sheet

Bookmark this table for everyday work:

| Goal | Command |
| :--- | :--- |
| **Try one tool temporarily** | `nix-shell -p jq` |
| **Try multiple tools together** | `nix-shell -p kubectl kubernetes-helm jq` |
| **Run one command and exit right away** | `nix-shell -p cowsay --run "cowsay hello"` |
| **Enter an isolated shell (hide host tools)** | `nix-shell --pure -p nodejs_22` |
| **Pure shell, but keep one host env var** | `nix-shell --pure --keep AWS_PROFILE -p awscli2` |
| **Allow unfree tools (Terraform, Vault, etc.)** | `NIXPKGS_ALLOW_UNFREE=1 nix-shell -p terraform` |
| **Load `shell.nix` in current directory** | `nix-shell` |
| **Run a custom script defined in `shell.nix`** | `nix-shell --run "check-cluster"` |
| **Load a custom `.nix` file name** | `nix-shell ci-tools.nix` |
| **Check if you are already inside `nix-shell`** | `echo $IN_NIX_SHELL` |
| **See which Nix Bash binary is running** | `echo $BASH` |
| **Open `nix-shell` using Zsh instead of Bash** | `nix-shell --run zsh` |
| **Get modern Bash 5+ (great on macOS)** | `nix-shell -p bashInteractive` |
| **Self-installing `.sh` script shebang** | `#!/usr/bin/env nix-shell` + `#!nix-shell -i bash -p jq curl` |
| **Free up unused disk space in `/nix/store`** | `nix-collect-garbage -d` |

---

## Further Reading & Official Resources

- [Devbox Complete Guide: Reproducible Dev Environments Without Learning Nix](/posts/2026-12-22-devbox-guide)
- [Nix Flakes Complete Guide: Reproducible Environments, `flake.lock`, and Flakes vs. `nix-shell`](/posts/2026-12-23-nix-flakes-guide)
- [Nix Package Building Shells Explained: Compiling & Debugging Packages in `nix-shell` and Nix Flakes](/posts/2026-12-23-nix-package-building-shells-guide)
- [Nix.dev — Ad-Hoc Shell Environments Tutorial](https://nix.dev/tutorials/first-steps/ad-hoc-shell-environments)
- [Nix.dev — Declarative Reproducible Environments with `shell.nix`](https://nix.dev/tutorials/first-steps/declarative-shell)
- [NixOS Package Search (`search.nixos.org`)](https://search.nixos.org/packages)
- [Nixhub.io — Find Historical Package Versions for Pinning](https://www.nixhub.io/)
- [direnv + nix-direnv Integration Guide](https://github.com/nix-community/nix-direnv)
- [Say Goodbye to Containers - Ephemeral Environments with Nix Shell](https://youtu.be/0ulldVwZiKA)
- [Best Way To Manage Project Dependencies | Nix Shells](https://youtu.be/0YBWhSNTgV8)