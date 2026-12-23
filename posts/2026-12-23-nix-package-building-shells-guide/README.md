---
title: "Nix Package Building Shells Explained: Compiling & Debugging Packages in nix-shell and Nix Flakes"
description: "Learn how package building shells work in both classic nix-shell and Nix Flakes, understand using a package vs. building a package, master nativeBuildInputs, buildInputs, and inputsFrom, write default.nix and flake.nix derivations, and run Nix build phases interactively."
date: 2026-12-23
tags:
  - Nix
  - nix-shell
  - Nix Flakes
  - Linux
  - Package Management
  - Local Development
  - DevOps
  - Reproducibility
draft: false
---

When most developers first discover Nix, they use it to grab ready-made CLI tools like `jq`, `kubectl`, or `nodejs` (covered in our [Nix Shell Guide](/posts/2026-12-22-nix-shell-guide) and [Nix Flakes Guide](/posts/2026-12-23-nix-flakes-guide)).

Wait until you discover what `nix-shell` and `nix develop` were **originally built for**: **package building shells**.

Have you ever cloned an open-source C, Rust, Go, or Python repository, tried to compile it, and immediately hit errors like `Package openssl was not found in the pkg-config search path` or `fatal error: zlib.h: No such file or directory`?

A **Nix package building shell** solves this in one command. Instead of giving you a finished binary to *run*, Nix reads a package's build recipe (called a **derivation**) and drops you into a terminal containing **every exact compiler, C header, shared library, and build flag** required to compile that software from source.

---

## 1. "Using a Package" vs. "Building a Package"

This is the single most important distinction in Nix, and it works in **both** classic `nix-shell` and modern Nix Flakes:

| What You Want to Do | Classic `nix-shell` | Modern Nix Flakes | What You Get Inside the Shell |
| :--- | :--- | :--- | :--- |
| **Use** a finished tool (`vim`) | `nix-shell -p vim` | `nix shell nixpkgs#vim` | The compiled `vim` binary is added to `$PATH` so you can edit files right away. |
| **Build / hack on** a package (`vim`) | `nix-shell '<nixpkgs>' -A vim` | `nix develop nixpkgs#vim` | **Not `vim` itself!** Instead, you get `gcc`, `make`, `ncurses` headers, and compiler flags needed to compile `vim` from source. |

Look closely at the flags:
- In **classic `nix-shell`**, **`-p`** (*packages*) gives you the finished tool, while **`-A`** (*attribute*) opens the **package building shell** for that derivation.
- In **Nix Flakes**, **`nix shell`** gives you the finished tool, while **`nix develop`** opens the **package building shell**.

---

## 2. Opening Build Shells for Existing Packages (`nixpkgs` & GitHub)

You don't need to write any Nix code to inspect or compile thousands of open-source projects. You can jump straight into their build environments from `nixpkgs` or GitHub!

### Method A: Classic `nix-shell`

```bash
# Enter the build environment for GNU Hello from your local nixpkgs channel
nix-shell '<nixpkgs>' -A hello

# Enter the build environment for bat (automatically provides rustc, cargo, pkg-config, etc.)
nix-shell '<nixpkgs>' -A bat

# Enter the build environment of a package from a remote Git tarball
nix-shell https://github.com/NixOS/nixpkgs/archive/nixos-24.11.tar.gz -A vim
```

### Method B: Modern Nix Flakes (`nix develop`)

```bash
# Enter the build environment for GNU Hello or Vim from nixpkgs
nix develop nixpkgs#hello
nix develop nixpkgs#vim

# Enter the build environment for bat (provides Rust toolchain + C libraries)
nix develop nixpkgs#bat

# Enter the build environment of a third-party repo hosted directly on GitHub!
nix develop github:Aylur/ags#ags

# Enter the build environment from an older NixOS release branch
nix develop github:nixos/nixpkgs/nixos-22.11#vim
```

For example, if you clone the `sharkdp/bat` source code from GitHub and run `nix develop nixpkgs#bat` (or `nix-shell '<nixpkgs>' -A bat`) inside that folder, `cargo build` works on the first try because Nix already configured the exact Rust compiler and C library headers `bat` needs!

---

## 3. What Nix Wires Up Under the Hood (`nativeBuildInputs` vs. `buildInputs`)

On Ubuntu or Fedora, installing a `-dev` or `-devel` package dumps header files into `/usr/include` and libraries into `/usr/lib`. Nix never touches `/usr/include` or `/usr/lib`, so how does `gcc` or `cargo` find libraries inside `/nix/store/...`?

When Nix opens a package building shell, it reads two dependency lists from the package derivation and configures compiler wrappers automatically:

1. **`nativeBuildInputs` (Tools executed at build time)**
   Programs that run on your machine *while building* the software: compilers (`gcc`, `rustc`, `go`), build systems (`cmake`, `ninja`, `gnumake`), and helpers (`pkg-config`, `bison`). Nix places their `/bin` folders on your **`$PATH`**.
2. **`buildInputs` (Libraries linked into the target program)**
   Libraries your compiled binary links against (`zlib`, `openssl`, `ncurses`, `sqlite`). Nix automatically populates environment variables behind the scenes:
   - **`NIX_CFLAGS_COMPILE`**: Adds `-isystem /nix/store/...-zlib-dev/include` so C/C++ compilers find `#include <zlib.h>` automatically.
   - **`NIX_LDFLAGS`**: Adds `-L/nix/store/...-zlib/lib` so the linker finds `libz.so` automatically.
   - **`PKG_CONFIG_PATH`**: Points `pkg-config` to every `.pc` metadata file in `/nix/store/` (when `pkg-config` is in `nativeBuildInputs`).

You can see this magic live inside any build shell:

```bash
nix develop nixpkgs#curl
# (or: nix-shell '<nixpkgs>' -A curl)

[nix-shell]$ echo "$NIX_CFLAGS_COMPILE"
[nix-shell]$ echo "$NIX_LDFLAGS"
[nix-shell]$ echo "$PKG_CONFIG_PATH"
```

---

## 4. Running Nix Build Phases Step-by-Step (Interactive Debugging)

Normally, when Nix builds a package with `nix-build` or `nix build`, it runs inside a locked-down sandbox from start to finish. If step 4 of a 20-minute build fails, re-running the whole build from scratch is painful.

Inside a **package building shell**, you can execute Nix's exact build phases **one step at a time** in a temporary directory!

Try this hands-on experiment right now (works identically in **both** `nix-shell` and `nix develop`):

```bash
# 1. Always create an empty scratch directory first so source files unpack cleanly
mkdir -p /tmp/build-hello && cd /tmp/build-hello

# 2. Enter GNU Hello's package building shell
#    Pick EITHER classic nix-shell OR Nix Flakes:
nix-shell '<nixpkgs>' -A hello
# OR:
nix develop nixpkgs#hello
```

Once inside `[nix-shell:/tmp/build-hello]$`, run the standard `stdenv` phases using **`runPhase`**:

```bash
# Step 1: Download and extract the upstream source tarball (hello-2.12.1.tar.gz)
#         and automatically cd into the unpacked source folder!
[nix-shell:/tmp/build-hello]$ runPhase unpackPhase

# Step 2: Apply any Nixpkgs patches
[nix-shell:/tmp/build-hello/hello-2.12.1]$ runPhase patchPhase

# Step 3: Point $out to a writable local folder!
#         (By default, $out points to read-only /nix/store/..., which would fail on install)
[nix-shell:/tmp/build-hello/hello-2.12.1]$ export out="$PWD/_install"

# Step 4: Run ./configure with all Nix flags (--prefix=$out, etc.)
[nix-shell:/tmp/build-hello/hello-2.12.1]$ runPhase configurePhase

# Step 5: Compile the binary (runs `make`)
[nix-shell:/tmp/build-hello/hello-2.12.1]$ runPhase buildPhase

# Step 6: Run the test suite (optional)
[nix-shell:/tmp/build-hello/hello-2.12.1]$ runPhase checkPhase

# Step 7: Install compiled files into our local $out folder
[nix-shell:/tmp/build-hello/hello-2.12.1]$ runPhase installPhase

# Test the freshly compiled binary!
[nix-shell:/tmp/build-hello/hello-2.12.1]$ ./_install/bin/hello
Hello, world!

[nix-shell:/tmp/build-hello/hello-2.12.1]$ exit
```

> **Why Use `runPhase buildPhase` Instead of Typing `buildPhase` Directly?**
> In Nixpkgs, some packages define phases as shell functions while newer derivations define them as string variables. `runPhase <name>` handles **both** automatically and runs pre/post hooks properly!
>
> Want to see the exact Bash commands inside a phase before running it? Run `type configurePhase` or `echo "$configurePhase"`.

### Handy Flakes Shortcut Flags

With `nix develop`, you can even trigger phases directly from your command line:

```bash
mkdir -p /tmp/hello-fast && cd /tmp/hello-fast
nix develop nixpkgs#hello --unpack --configure --build
```

---

## 5. Creating Your Own Package & Build Shell With Classic `nix-shell` (`default.nix`)

Now let's package our own small C program that links against the **`zlib`** compression library, and see how `default.nix`, `shell.nix`, `nix-build`, and `nix-shell` fit together.

### Step 1: Create a Tiny C Program (`main.c`)

Create a new project folder and add `main.c`:

```c
// main.c
#include <stdio.h>
#include <zlib.h>

int main(void) {
    printf("Compiled cleanly with Nix! zlib version: %s\n", zlibVersion());
    return 0;
}
```

If you try running `gcc main.c -lz` on a clean laptop without `zlib` headers installed globally, compilation fails immediately because `<zlib.h>` and `libz` are missing.

### Step 2: Write the Package Recipe in `default.nix`

In classic Nix, **`default.nix`** defines how to build and package your project using `pkgs.stdenv.mkDerivation`:

```nix
# default.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.stdenv.mkDerivation {
  pname = "zlib-demo";
  version = "0.1.0";

  src = ./.;

  # Build-time tools (stdenv already includes gcc and make automatically!)
  nativeBuildInputs = [
    pkgs.pkg-config
  ];

  # Linked C libraries & headers
  buildInputs = [
    pkgs.zlib
  ];

  buildPhase = ''
    runHook preBuild
    $CC main.c -lz -o zlib-demo
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    cp zlib-demo $out/bin/
    runHook postInstall
  '';
}
```

Now look at the **two things** `default.nix` gives you out of the box, even **without** creating a `shell.nix` file:

1. **Build the production package (`nix-build`):**
   ```bash
   nix-build
   ./result/bin/zlib-demo
   # Output: Compiled cleanly with Nix! zlib version: 1.3.1
   ```
2. **Enter the interactive package building shell (`nix-shell`):**
   When a directory has `default.nix` (and no `shell.nix`), running **`nix-shell`** automatically opens the build shell of `default.nix`!
   ```bash
   nix-shell

   # Inside nix-shell, gcc and zlib headers/libs are already wired up!
   [nix-shell:~/zlib-demo]$ gcc main.c -lz -o local-test
   [nix-shell:~/zlib-demo]$ ./local-test
   Compiled cleanly with Nix! zlib version: 1.3.1
   [nix-shell:~/zlib-demo]$ exit
   ```

### Step 3: Add Dev-Only Tools Without Duplicating Dependencies (`shell.nix` + `inputsFrom`)

What if you also want heavy developer tools during coding, such as **`gdb`**, **`valgrind`**, or **`clang-tools` (`clangd` LSP)**, without slowing down your production `nix-build` with them?

Add a short **`shell.nix`** next to `default.nix` and use **`inputsFrom`** to inherit every dependency from `default.nix` automatically:

```nix
# shell.nix
{ pkgs ? import <nixpkgs> {} }:

let
  myPackage = import ./default.nix { inherit pkgs; };
in
pkgs.mkShell {
  # Automatically inherits nativeBuildInputs + buildInputs from default.nix!
  inputsFrom = [ myPackage ];

  # Extra tools ONLY for interactive local development
  packages = with pkgs; [
    gdb
    clang-tools
  ];

  shellHook = ''
    echo "Build shell ready for ${myPackage.pname}-${myPackage.version}!"
  '';
}
```

Now:
- **`nix-build`** reads `default.nix` (lean, fast production build).
- **`nix-shell`** reads `shell.nix` (all build dependencies from `default.nix` **plus** `gdb` and `clangd`!).

---

## 6. Creating Your Own Package & Build Shell With Nix Flakes (`flake.nix`)

With **Nix Flakes**, both `default.nix` (the package build recipe) and `shell.nix` (the extra dev tools) live cleanly inside **one `flake.nix` file**, locked reproducibly by `flake.lock`!

Here is the exact same `zlib-demo` project written as a modern cross-platform `flake.nix`:

```nix
# flake.nix
{
  description = "C + zlib package and build shell with Nix Flakes";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-24.11";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = fn:
        nixpkgs.lib.genAttrs supportedSystems (system:
          fn nixpkgs.legacyPackages.${system}
        );
    in
    {
      # 1. Production package recipe (`nix build` / `nix run`)
      packages = forAllSystems (pkgs: {
        default = pkgs.stdenv.mkDerivation {
          pname = "zlib-demo";
          version = "0.1.0";
          src = ./.;

          nativeBuildInputs = [ pkgs.pkg-config ];
          buildInputs = [ pkgs.zlib ];

          buildPhase = ''
            runHook preBuild
            $CC main.c -lz -o zlib-demo
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            mkdir -p $out/bin
            cp zlib-demo $out/bin/
            runHook postInstall
          '';
        };
      });

      # 2. Interactive build & dev shell (`nix develop`)
      #    (Optional! If omitted, `nix develop` automatically opens the build shell of `packages.default`!)
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.default ];

          packages = with pkgs; [
            gdb
            clang-tools
          ];

          shellHook = ''
            echo "Flake build shell ready! Run 'gcc main.c -lz -o local-test' or 'runPhase buildPhase'."
          '';
        };
      });
    };
}
```

### Testing All Three Flake Workflows

*(Remember: if your folder is a Git repository, run `git add main.c flake.nix` first so Nix Flakes can see your files!)*

```bash
# 1. Build the package into ./result/bin/zlib-demo
nix build
./result/bin/zlib-demo

# 2. Build AND execute the binary in one step
nix run

# 3. Enter the interactive package building + debugging shell
nix develop
[nix-shell:~/zlib-demo]$ gcc -g main.c -lz -o debug-demo
[nix-shell:~/zlib-demo]$ gdb --batch -ex "run" ./debug-demo
```

> **Good to Know:** Notice the comment on `devShells` above! If your `flake.nix` **only** defines `packages.<system>.default` and omits `devShells` completely, running **`nix develop`** still works and automatically drops you straight into the package building shell of `packages.<system>.default`! You only need `devShells` with `inputsFrom` when you want extra dev-only tools like `gdb` or a custom `shellHook`.

---

## 7. Quick Reference: Classic `nix-shell` vs. Nix Flakes Build Shells

Bookmark this comparison table whenever you are compiling or packaging software:

| Task | Classic (`nix-shell` / `nix-build`) | Modern Flakes (`nix develop` / `nix build`) |
| :--- | :--- | :--- |
| **Use** a finished binary (`vim`) | `nix-shell -p vim` | `nix shell nixpkgs#vim` |
| **Enter build shell** of a `nixpkgs` pkg | `nix-shell '<nixpkgs>' -A vim` | `nix develop nixpkgs#vim` |
| **Enter build shell** of a GitHub repo | `nix-shell <tarball-url> -A pkg` | `nix develop github:owner/repo#pkg` |
| **Build** local project derivation | `nix-build` *(reads `default.nix`)* | `nix build` *(reads `flake.nix` `packages.default`)* |
| **Run** local built package directly | `nix-build && ./result/bin/app` | `nix run` |
| **Enter local project's build shell** | `nix-shell` *(reads `shell.nix`, or falls back to `default.nix`)* | `nix develop` *(reads `devShells.default`, or falls back to `packages.default`)* |
| **Inherit package deps in dev shell** | `inputsFrom = [ (import ./default.nix { inherit pkgs; }) ];` | `inputsFrom = [ self.packages.${system}.default ];` |
| **Run a build phase interactively** | `runPhase unpackPhase` / `runPhase buildPhase` | `runPhase unpackPhase` / `nix develop --build` |
| **Test `installPhase` locally** | `export out="$PWD/_out" && runPhase installPhase` | `export out="$PWD/_out" && runPhase installPhase` |

---

## Further Reading & Official Resources

- [Nix Shell Complete Guide: Temporary Tools & `shell.nix` Basics](/posts/2026-12-22-nix-shell-guide)
- [Nix Flakes Complete Guide: `flake.lock` & Flakes vs. `nix-shell`](/posts/2026-12-23-nix-flakes-guide)
- [Nix.dev — Packaging Existing Software with `stdenv.mkDerivation`](https://nix.dev/tutorials/packaging-existing-software)
- [Nixpkgs Manual — Standard Environment (`stdenv`) & Build Phases](https://nixos.org/manual/nixpkgs/stable/#chap-stdenv)
- [Nix Reference Manual — `nix develop` Command](https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-develop)
- [Best Way To Manage Project Dependencies | Nix Shells](https://youtu.be/0YBWhSNTgV8)
