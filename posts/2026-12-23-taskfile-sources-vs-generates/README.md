---
title: "Taskfile sources vs. generates Explained: Smart Task Skipping, Fingerprinting, and Watch Mode Gotchas"
description: "Understand the exact difference between sources and generates in Taskfile (go-task), how checksum vs. timestamp skipping works, why test tasks accidentally get skipped, and how method: none and interval behave in watch mode."
date: 2026-12-23
tags:
  - Taskfile
  - CI/CD
  - DevOps
  - Build Systems
  - Local Development
  - Automation
draft: false
---

In **[Task (`Taskfile.yml`)](/posts/2026-12-22-taskfile)**, `sources` and `generates` work together to answer one question: **can Task safely skip this step because nothing has changed?**

Used properly on build and code-generation steps, they save minutes of wasted rebuilds. Used in the wrong place (such as integration test tasks), they can quietly skip commands you expected to run!

| Key | Meaning | Role in Task |
| :--- | :--- | :--- |
| **`sources`** | Files the task **reads** (inputs) | Watched for changes (and monitored in `--watch` mode) |
| **`generates`** | Files the task **produces** (outputs) | Checked to confirm the output artifact still exists (and is fresh) |

---

## 1. How Task Decides Whether to Skip a Task (`method:`)

Task supports three change-detection methods, configured per task (or globally) with **`method:`**:

- **`checksum`** *(default)*: Hashes all files matching `sources` and saves the hash inside a local `.task/checksum/` folder. Task skips the run if **the source hash is unchanged** AND **every file listed in `generates` exists on disk**.
- **`timestamp`**: Works like classic GNU `Make`. Task skips the run if **every `generates` file has a newer modification timestamp** than every `sources` file. *(Requires both `sources` and `generates`.)*
- **`none`**: Disables up-to-date skipping completely so the task **always runs**, while still letting `sources` define which files trigger **`task --watch`**!

Without `sources`, Task has nothing to hash or compare, so the task always runs.

> **Git Tip:** Because `checksum` mode caches hashes locally inside **`.task/`**, always add `.task/` to your project's `.gitignore`!

---

## 2. Standard Build Example (Where Both Shine)

Build and code-generation steps are the textbook home for `sources` + `generates`:

```yaml
version: '3'

tasks:
  build:
    desc: Compile the Go binary
    sources:
      - src/**/*.go
      - go.mod
      - go.sum
      - exclude: src/**/*_test.go
    generates:
      - bin/app
    cmds:
      - go build -o bin/app ./src
```

*(Notice `exclude:`: you can exclude test files or temporary files right inside `sources` so editing a unit test doesn't trigger an unnecessary binary rebuild!)*

Look at how Task behaves across four common situations:

```bash
# 1. First run: compiles bin/app and records source checksum in .task/
$ task build
task: [build] go build -o bin/app ./src

# 2. Second run (no files edited): skipped instantly!
$ task build
task: Task "build" is up to date

# 3. Delete the output binary (even without touching .go files): rebuilds!
$ rm bin/app && task build
task: [build] go build -o bin/app ./src

# 4. Edit any .go file in src/: checksum changes, so it rebuilds!
```

Notice step 3: **that is why `generates` matters even in `checksum` mode.** If you listed `sources` alone and deleted `bin/app`, Task would think the checksum was still valid and skip the build! Listing `generates: [bin/app]` proves the output artifact is actually present on disk.

---

## 3. Common Gotcha: Putting `generates` on a `test` Task

Suppose you have a Kubernetes workflow where `package-generate` builds `manifests.yaml`, and `test` applies those manifests and runs Chainsaw tests:

```yaml
# Anti-pattern: putting `generates` on the test task!
tasks:
  package-generate:
    cmds:
      - timoni build app ./package > manifests.yaml

  test:
    deps:
      - package-generate
    sources:
      - package/**/*.cue
      - tests/**/*.yaml
    generates:
      - manifests.yaml   # <-- Problem!
    cmds:
      - kubectl apply --filename manifests.yaml
      - chainsaw test ./tests
```

### Why This Breaks

1. `test`'s own `cmds` do **not** create `manifests.yaml`; the `package-generate` dependency creates it.
2. Once `manifests.yaml` exists on disk and neither the `.cue` nor `.yaml` files have changed, Task marks **`test` itself as "up to date" and skips it!**
3. Even if your Kubernetes cluster was recreated, a pod crashed, or the previous Chainsaw test failed halfway through, running `task test` again prints `task: Task "test" is up to date` and refuses to run your tests!

### Three Clean Ways to Fix It

#### Option A (Simplest): Drop `sources` and `generates` From `test`, Move Them to `package-generate`
Put `sources` and `generates` on the task that **actually produces the file** (`package-generate`), and let `test` run every time:

```yaml
tasks:
  package-generate:
    desc: Generate Kubernetes manifests from CUE
    sources:
      - package/**/*.cue
    generates:
      - manifests.yaml
    cmds:
      - timoni build app ./package > manifests.yaml

  test:
    desc: Validate manifests and run integration tests
    deps:
      - package-generate
    cmds:
      - kubectl apply --filename manifests.yaml
      - chainsaw test ./tests
```

#### Option B (Best When You Also Use `task --watch test`): Add `method: none`
What if you still want `sources` on `test` so **`task --watch test`** knows which files to monitor while coding, *without* ever skipping normal `task test` runs? Set **`method: none`**:

```yaml
  test:
    desc: Validate manifests and run integration tests
    method: none
    sources:
      - package/**/*.cue
      - tests/**/*.yaml
    interval: 20s
    deps:
      - package-generate
    cmds:
      - kubectl apply --filename manifests.yaml
      - chainsaw test ./tests
```

Now `task test` **always executes**, while `task --watch test` still watches both `package/**/*.cue` and `tests/**/*.yaml`!

#### Option C (One-Off Override): Use `--force`
Anytime you want to bypass up-to-date checks for a single command without editing `Taskfile.yml`, pass **`--force`** (or **`-f`**):

```bash
task test --force
```

*(Tip: Use `-F` / `--force-all` if you want to force both the task **and** all of its `deps` to re-run!)*

---

## 4. Hands-On Watch Mode Example (`--watch`, `watch: true`, and `interval:`)

Watch mode is where `sources`, `generates`, `method: none`, and `interval:` all click together!

You can start watch mode in two ways:
1. **CLI flag (`task --watch test` or `task -w test`):** Best when you want `task test` to run **once** in CI/CD, and watch continuously only when you pass `-w` on your laptop.
2. **Task property (`watch: true`):** Best when you want a dedicated `task dev` or `task test-watch` shortcut that always watches without needing extra flags.

### Complete `Taskfile.yml` Example

Here is a complete setup combining a smart cached **`build`** step with a continuous **`test`** watcher:

```yaml
# Taskfile.yml
version: '3'

interval: 500ms # Global default watch interval (default is 100ms)

tasks:
  build:
    desc: Compile binary only when Go source files change
    sources:
      - src/**/*.go
    generates:
      - bin/app
    cmds:
      - mkdir -p bin
      - go build -o bin/app ./src

  test:
    desc: Build (if needed) and run tests
    method: none          # Never skip running tests!
    interval: 5s          # Per-task watch interval (wait 5s between runs)
    deps:
      - build
    sources:
      - src/**/*.go
      - tests/**/*.yaml
    cmds:
      - ./bin/app --check
      - echo "Running test suite against ./tests..."

  test-watch:
    desc: Continuously watch files and re-run tests on save
    watch: true
    cmds:
      - task: test
```

### Seeing Watch Mode in Action

Start watching in one terminal window while editing files in another:

```bash
$ task --watch test
task: Started watching for tasks: test
task: [build] mkdir -p bin
task: [build] go build -o bin/app ./src
task: [test] ./bin/app --check
task: [test] echo "Running test suite against ./tests..."
Running test suite against ./tests...
```

Now watch what happens across two different file edits:

```bash
# Scenario 1: You edit ONLY `tests/login.yaml` and press Save
# -> `build` sees `src/**/*.go` did NOT change, so compilation is skipped!
# -> `test` still runs immediately because `method: none` is set!
task: Task "build" is up to date
task: [test] ./bin/app --check
task: [test] echo "Running test suite against ./tests..."
Running test suite against ./tests...

# Scenario 2: You edit `src/main.go` and press Save
# -> `build` detects the changed .go checksum and recompiles `bin/app`!
# -> `test` runs right after using the fresh binary!
task: [build] mkdir -p bin
task: [build] go build -o bin/app ./src
task: [test] ./bin/app --check
task: [test] echo "Running test suite against ./tests..."
Running test suite against ./tests...
```

Press **`Ctrl+C`** anytime to stop watching cleanly.

### What `interval:` Actually Does

Beginners often confuse `interval:` with task skipping, **but `interval:` has zero effect on normal one-shot `task` runs.**

- `interval:` **only** applies in **watch mode** (`--watch` or `watch: true`).
- By default, Task checks watched `sources` every **`100ms`**. If a slow task (like applying Kubernetes manifests and running Chainsaw tests) takes 10 seconds and you hit `Ctrl+S` twice in two seconds, a second run can start before the first finishes.
- Setting `interval: 20s` (or passing `task --watch --interval 20s test`) waits 20 seconds between watch cycles so rapid file saves batch into **one** clean run!

---

## 5. Quick Rule of Thumb

Whenever you write a task in `Taskfile.yml`, ask two quick questions:

- **`sources`:** *"Which input files, when edited, require this task to run again?"*
- **`generates`:** *"Which output files on disk prove this task's build artifact already exists?"* (If the task doesn't write a file, such as unit tests, cluster deployments, or linters, leave `generates` out or set `method: none`!)

---

## Further Reading

- [Taskfile Complete Guide: Modern Replacement for Makefile & Local-to-CI Pipelines](/posts/2026-12-22-taskfile)
- [Task Official Docs: Prevent Unnecessary Work (Fingerprinting)](https://taskfile.dev/usage/#prevent-unnecessary-work)
