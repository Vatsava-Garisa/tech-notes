
| | |
|---|---|
| **Prerequisites** | None. You should be comfortable with a terminal and with `npm`/`node` workflows. |
| **Reading time** | ~45 min (plus ~30 min for exercises) |
| **Go version notes** | Written against **Go 1.27.x**. Go 1.27.0 was released 2026-08-19; 1.27.1 followed on 2026-09-01. Only the two newest major releases (**1.26 and 1.27**) receive fixes. Version-specific features are marked like *(Go 1.24+)*. |
| **How examples were verified** | ✅ = executed in a sandbox. The sandbox could only install **Go 1.24.13**, so output wording (e.g. the `go` line `go mod init` writes) can differ slightly from 1.27. ⚠️ = not executed (needs Docker or network access to the module proxy). |

---

## 1. TL;DR

- Install **one** `go` binary. It *is* the compiler, package manager, formatter, test runner, doc viewer, and linter-lite. There is no `nvm`/`npm`/`eslint`/`prettier`/`jest` stack to assemble.
- A **module** (a directory tree with a `go.mod` file) is the unit of versioning. A **package** (one directory of `.go` files) is the unit of compilation and namespacing. `GOPATH` is now just a cache/bin location, not a place you write code.
- `go.mod` = `package.json` (minimum versions, plus the Go version). `go.sum` = *integrity hashes*, **not** a lockfile. Commit both.
- Since Go 1.21 the `go` line in `go.mod` is a **mandatory minimum**, and `GOTOOLCHAIN=auto` (default) will download a newer toolchain automatically if your `go.mod` requires one.
- The core loop is `go run .` → `go fmt ./...` → `go vet ./...` → `go test ./...` → `go build`. Run the last four in CI.
- `go build` produces a **single self-contained binary**. With `CGO_ENABLED=0` it's fully static, and you cross-compile with just `GOOS`/`GOARCH`.
- The compiler is strict: **unused imports and unused local variables are compile errors**. `gofmt` formatting is not up for debate.
- Version numbers come from **git tags** via a module proxy. There's no `npm publish`; there's no registry account.

---

## 2. Mental model for JS/TS devs

### Side-by-side mapping

| JS / Node world | Go world | Notes |
|---|---|---|
| `node`, `nvm`, `volta` | `go` + `GOTOOLCHAIN` | The `go` command downloads the toolchain your `go.mod` asks for. Version managers are optional. |
| `package.json` | `go.mod` | Module path, Go version, dependencies, tools. |
| `package-lock.json` | `go.mod` + `go.sum` | Go's resolver (MVS) is deterministic *without* a lockfile. `go.sum` only verifies integrity. |
| `node_modules/` (per project) | Module cache `$GOMODCACHE` (shared, read-only) | Default `~/go/pkg/mod`. Nothing is copied into your project (unless you `go mod vendor`). |
| `npm install` | `go mod tidy` / `go get` | `go run`/`go build` do **not** modify `go.mod` (since Go 1.16). |
| `npm install -g foo` | `go install example.com/foo@latest` | Lands in `$GOBIN` (default `~/go/bin`). |
| `npx foo` | `go run example.com/foo@latest` | |
| `devDependencies` + `npx` | `tool` directive + `go tool foo` *(Go 1.24+)* | Pin dev tools per project. |
| `npm run <script>` | `Makefile` / `just` / `task` / `go generate` | Go has **no** script runner. |
| `tsc` | `go build` | Compile to a native binary; no runtime. |
| `ts-node` / `tsx` / `node file.js` | `go run .` | Compiles to a temp binary then executes. It's *not* an interpreter. |
| `nodemon` | `air` (or `watchexec`) | Third-party. |
| ESLint | `go vet` + `staticcheck` / `golangci-lint` | `go vet` ships with Go. |
| Prettier | `gofmt` / `go fmt` | Built in, zero config, universal. |
| Jest / Vitest | `go test` | Built in. See topic 12. |
| npm registry, `npm publish` | git tags + `proxy.golang.org` | Publish = push a semver tag. |
| Monorepo workspaces | `go.work` *(Go 1.18+)* | Multi-module local development. |
| `npm audit` | `govulncheck` | |
| Docker image with Node + `node_modules` | Docker image with **one binary** | `scratch` / distroless is normal. |

### Where JS intuition will mislead you

1. **A file is not a module.** In Go, the *directory* is the package. Every `.go` file in a directory that says `package foo` shares one scope. You don't `import` sibling files; you just use their identifiers.
2. **`go.mod` versions are minimums, not ranges.** There is no `^1.2.3`. If you require `v1.2.3` you get `v1.2.3`, unless another dependency needs something newer. The resolver never "helpfully" jumps to the latest (see §7, MVS).
3. **`go.sum` isn't a lockfile.** Deleting it doesn't change what versions you build; it only removes the integrity check (which is regenerated).
4. **Your code is compiled, not interpreted.** Type errors, unused imports and unused variables stop the build; there is no "warning" tier. This feels hostile for a week, then becomes a feature.
5. **There is no `npm install` step that "just runs".** If a dependency is missing, `go run` fails and tells you which `go get` to run. It won't silently mutate `go.mod`.
6. **Formatting is settled.** Tabs for indentation, one canonical style. Never configure it, never argue about it.
7. **Exported vs. unexported is spelled with capitalization** (`Hello` is public, `hello` is package-private). No `export` keyword. (Full treatment in topic 10.)
8. **No runtime on the server.** No Node version to match, no `node_modules` in the image. You ship a binary.

---

## 3. Core concepts

### 3.1 Installing Go

**Recommended:** the official installers/tarballs from <https://go.dev/dl/>.

```bash
# Linux (amd64). Replace the version with the latest 1.27.x patch release.
curl -LO https://go.dev/dl/go1.27.1.linux-amd64.tar.gz
sudo rm -rf /usr/local/go
sudo tar -C /usr/local -xzf go1.27.1.linux-amd64.tar.gz

# ~/.bashrc or ~/.zshrc
export PATH="$PATH:/usr/local/go/bin:$HOME/go/bin"

go version        # go version go1.27.1 linux/amd64
```

Other routes:

| Platform | Command | Caveat |
|---|---|---|
| macOS | `brew install go` or the `.pkg` installer | Go 1.27 requires **macOS 13 Ventura or later**. |
| Windows | Official `.msi`, or `winget`/`scoop` | |
| Linux (distro packages) | `apt`/`dnf` | **Often stale.** In the sandbox used for this guide, Ubuntu 24.04's `golang-go` package was Go **1.22**. Prefer the tarball. |
| Version managers | `mise`, `asdf`, or `go install golang.org/dl/goX.Y.Z@latest` | Rarely needed now that `GOTOOLCHAIN` exists. |
| Docker | `golang:1.27` image | Good for CI/builds. Don't ship it. |

**Go's release policy:** a new major version lands roughly every **February and August**; each major release is supported until two newer ones exist. There is **no LTS**. The Go 1 compatibility promise means upgrades are normally low-risk, so upgrade routinely.

### 3.2 GOROOT, GOPATH, and modules (the history you need to skip)

| Term | What it is today |
|---|---|
| `GOROOT` | Where the Go distribution lives (`/usr/local/go`). You almost never touch it. |
| `GOPATH` | Defaults to `~/go`. Holds `pkg/mod` (module cache) and `bin/` (`go install` output). **You do not put your source code here.** |
| Modules | Since Go 1.16, module mode is the default and the norm. Old tutorials that say "put your code in `$GOPATH/src`" describe a pre-modules era. Ignore them. |

```bash
go env GOROOT GOPATH GOMODCACHE GOCACHE GOBIN GOPROXY GOSUMDB GOTOOLCHAIN
```

Useful things to know about `go env`:

- `go env -w KEY=value` persists a setting to the user config file (`go env GOENV` shows where). `go env -u KEY` removes it.
- `GOFLAGS` lets you set default flags (e.g. `-mod=readonly`).
- Setting the real process environment variable always beats `go env -w`.

### 3.3 Modules and `go.mod`

```bash
mkdir hello && cd hello
go mod init example.com/hello     # module path = import path prefix
```

A `go.mod` you'll meet in real projects:

```go
module github.com/acme/orders-api      // module path; also the import prefix

go 1.26.0                              // MINIMUM Go version; also sets language semantics

toolchain go1.27.1                     // (optional) preferred toolchain; auto-managed

require (
	github.com/go-chi/chi/v5 v5.2.0    // direct dependency (minimum version)
	golang.org/x/sync v0.10.0
)

require (
	github.com/some/transitive v1.4.0 // indirect
)

replace github.com/acme/shared => ../shared    // local override (dev only!)

tool github.com/sqlc-dev/sqlc/cmd/sqlc         // (Go 1.24+) pinned dev tool

ignore ./node_modules                          // (Go 1.25+) directories the go command should skip
```

> The versions above are illustrative. Don't copy them.

Directive cheat sheet:

| Directive | Purpose |
|---|---|
| `module` | The module's path. Convention: the repo URL (`github.com/you/repo`). For code that will never be imported you can use anything (`example.com/hello`), but a real path is easier to live with. |
| `go` | Minimum Go version to build this module. **Mandatory since Go 1.21**. Also controls language semantics: e.g. the per-iteration loop variable behavior depends on the module's `go` version being ≥ 1.22. |
| `toolchain` | Preferred toolchain; can be newer than `go`. |
| `require` | Dependencies at their **minimum** required version. `// indirect` marks transitive deps not imported by your code. |
| `replace` | Redirect a module (to a fork or a local dir). Only honored in the **main** module. |
| `exclude` / `retract` | Ban a bad version / mark your own published versions as bad. |
| `tool` *(1.24+)* | Executables your project depends on (code generators, linters). |
| `ignore` *(1.25+)* | Directories to skip for `./...` patterns. |
| `godebug` | Per-module runtime compatibility settings. |

**`go mod init` and the `go` line** *(Go 1.26+)*: running `go mod init` with a Go 1.N toolchain now writes `go 1.(N-1).0`, i.e. one release behind, to encourage modules that work with currently supported versions. With Go 1.27.x you'll get `go 1.26.0`. Use `go get go@1.27.0` to raise it deliberately. (The sandbox's Go 1.24.13 predates this and wrote `go 1.24.13`.)

**Semantic import versioning:** major versions ≥ 2 are part of the module path (`github.com/go-chi/chi/v5`, `.../v2`). v0/v1 have no suffix. If you see `/v5` in an import, that's not a typo.

**Pseudo-versions:** untagged commits are addressed like `v0.0.0-20260101120000-abcdef123456`. You'll see them for forks and unreleased fixes.

### 3.4 Toolchain management (Go 1.21+)

The `go` command you installed is a *launcher* plus a bundled toolchain. Which toolchain actually compiles your code is decided by `GOTOOLCHAIN` plus the `go`/`toolchain` lines:

- Default `GOTOOLCHAIN=auto`: if `go.mod` requires a newer Go than the one you have, the `go` command **downloads it** (as the module `golang.org/toolchain`, checksummed via the Go checksum DB) and runs it. It prints a `go: ... switching to go1.X.Y` notice when it switches mid-command.
- `GOTOOLCHAIN=local`: only ever use the bundled toolchain; **fail** if `go.mod` needs newer.
- `GOTOOLCHAIN=go1.26.2`: force a specific version (handy for testing on the older supported release).
- `GOTOOLCHAIN=go1.27.1+auto`: use that as the default, but still upgrade if `go.mod` demands.
- `GOTOOLCHAIN=path` / `<name>+path`: look only in `PATH`, never download.
- Debugging *(Go 1.24+)*: `GODEBUG=toolchaintrace=1 go version` traces the selection.

Manage the requirement with `go get`, not by editing the file:

```bash
go get go@latest            # bump go line to the latest release
go get go@1.27.1 toolchain@none
GOTOOLCHAIN=go1.26.2 go test ./...   # try your code on the older supported release
```

Trade-off: `auto` is convenient for developers but means CI/Docker might silently download a toolchain. Many teams set `GOTOOLCHAIN=local` in Docker builds so an image/`go.mod` mismatch fails loudly instead of at runtime-download.

### 3.5 The commands you'll use daily

| Command | What it does |
|---|---|
| `go run .` | Compile the package in the current dir to a temp binary and run it. Use `.` (the package), not `main.go`, once you have >1 file. |
| `go build` | Compile. For a `main` package writes an executable (`-o` to name it). For a library it just checks it compiles. |
| `go install` | Build **and** put the binary in `$GOBIN`. With `pkg@version` it installs a tool from anywhere. |
| `go fmt ./...` | Runs `gofmt -l -w` on packages. |
| `go vet ./...` | Static checks for likely bugs (Printf verb mismatches, copying locks, unreachable code, ...). |
| `go test ./...` | Build and run tests. Also runs a **subset of vet checks**. Results are cached. |
| `go mod tidy` | Add missing / remove unused requirements; sync `go.sum`. Run before every commit that changes imports. |
| `go get pkg@ver` | Add/upgrade/downgrade a dependency (or `go@`/`toolchain@`, or `-tool`). |
| `go mod download` / `verify` | Prefetch modules / check the cache against `go.sum`. |
| `go mod why -m x` / `go mod graph` | "Why is this in my build?" / dump the module graph. |
| `go list -m -u all` | List modules with available updates. |
| `go list ./...` | List packages (great with `-f` templates). |
| `go doc net/http.Server` | Docs in the terminal. `-all`, `-src`, `-short` flags. `go doc pkg@version` and `-ex` *(1.27+)*. |
| `go env` / `go version` | Inspect environment / toolchain. `go version -m <binary>` prints the module info embedded in a binary. |
| `go clean -cache` / `-modcache` | Nuke the build cache / module cache (rarely needed). |
| `go generate ./...` | Run `//go:generate` directives (codegen). |
| `go fix ./...` | **Modernizers** (*Go 1.26+ rewrite*): rewrites code to newer idioms/APIs. Review the diff like any refactor. Go 1.27 adds more modernizers. |
| `go work init/use` | Multi-module workspaces. |
| `go tool <name>` | Run a tool declared with a `tool` directive *(1.24+)*, or a built-in one (`pprof`, `trace`, `vet`...). |

Common `build` flags:

| Flag / env | Meaning |
|---|---|
| `-o path` | Output file (or directory if it ends in `/` when building several `main` packages). |
| `-race` | Enable the data race detector (needs cgo on most platforms). Use in tests and staging, not prod builds. |
| `-trimpath` | Strip local filesystem paths from the binary (reproducible builds, no leaking `/home/you`). |
| `-ldflags "-s -w"` | Drop symbol table (`-s`) and DWARF debug info (`-w`): smaller binary, weaker debugging. |
| `-ldflags "-X main.version=1.2.3"` | Set a **string variable** at link time (version stamping). |
| `GOOS=… GOARCH=…` | Cross-compile. `go tool dist list` prints valid pairs. |
| `CGO_ENABLED=0` | Pure-Go build; fully static binary. |

### 3.6 Editor and tooling

- **gopls** is the language server behind every editor (completion, go-to-definition, rename, find references, refactors, diagnostics). The VS Code **Go** extension (from the Go team) installs and updates it for you. GoLand bundles its own analysis.
- Minimum VS Code settings:

```json
{
  "[go]": {
    "editor.formatOnSave": true,
    "editor.codeActionsOnSave": { "source.organizeImports": "explicit" }
  }
}
```

- **Delve** (`dlv`) is the debugger. The VS Code extension can install it.
- Lint: start with `go vet`, add **staticcheck**, and graduate to **golangci-lint** (a runner for many linters; its v2 config file starts with `version: "2"`. Check its docs for the current schema).
- Vulnerabilities: `go install golang.org/x/vuln/cmd/govulncheck@latest`, then `govulncheck ./...`.
- Live reload: `go install github.com/air-verse/air@latest`, then `air init` and `air`. Or pin it per project with `go get -tool github.com/air-verse/air@latest` and run `go tool air`.

### 3.7 Project layout

**What the toolchain actually enforces** (everything else is convention):

| Rule | Effect |
|---|---|
| One package per directory (plus optional `_test` external test package) | Mixed package names in one dir = compile error. |
| `internal/` directory | Packages under `x/internal/...` can only be imported by code rooted at `x/`. Compiler-enforced encapsulation. |
| `testdata/`, dirs starting with `.` or `_` | Ignored by `./...` patterns. |
| `vendor/` | Used automatically if present and consistent (see §7). |
| `*_test.go` | Only compiled for `go test`. |
| `package main` + `func main()` | The only way to get an executable. |

**Conventions (community, not law).** The Go team's guide, "Organizing a Go module" (<https://go.dev/doc/modules/layout>), recommends starting simple. This is my summary plus opinion:

```
orders-api/
├── go.mod
├── go.sum
├── Makefile
├── Dockerfile
├── cmd/
│   └── api/
│       └── main.go          # thin: wire dependencies, start server
├── internal/                # everything private to this module
│   ├── httpapi/             # handlers, middleware
│   ├── orders/              # business logic
│   └── store/               # Postgres/Redis access
├── migrations/              # SQL files
└── web/                     # (optional) the Angular app lives in its own repo or here
```

- **Start flat**: for a small tool, a `main.go` + a couple of files in the root is perfectly idiomatic.
- Add `cmd/<binary>/` **when you have more than one binary** (or want a clean root).
- Use `internal/` by default for application code. It's free encapsulation.
- `pkg/` is a *contested* convention. It's common in older/larger repos but the Go team doesn't recommend it; I'd skip it unless you're building a library others import and want to signal "public API lives here".
- **Don't** create `src/`, `models/`, `controllers/`, `utils/` mirror-images of MVC frameworks. Package names should describe *what it provides* (`orders`, `store`), not a layer type. Topic 23 revisits architecture.

### 3.8 The daily workflow (Node → Go)

| Step | Node/TS | Go |
|---|---|---|
| New project | `npm init -y` | `go mod init github.com/you/proj` |
| Add a dep | `npm i express` | `go get github.com/go-chi/chi/v5@latest` (or just import it, then `go mod tidy`) |
| Run | `npx tsx src/index.ts` | `go run ./cmd/api` |
| Live reload | `nodemon` | `air` |
| Format | `prettier --write .` | `go fmt ./...` |
| Lint / type-check | `eslint . && tsc --noEmit` | `go vet ./...` (+ `staticcheck`/`golangci-lint`) |
| Test | `jest` | `go test ./...` |
| Build | `tsc` / `esbuild` | `go build -o bin/api ./cmd/api` |
| Ship | image with Node + deps | image with **one** static binary |

---

## 4. Examples

### Example 1 — Hello, world ✅

```go
// main.go
package main

import "fmt"

func main() {
	fmt.Println("Hello, Go!")
}
```

```bash
$ go run main.go
Hello, Go!
```

Every executable needs `package main` and `func main()`. `go run` compiles to a temp dir and executes; no binary is left behind.

### Example 2 — Make it a module, build a binary ✅

```bash
$ go mod init example.com/hello
go: creating new go.mod: module example.com/hello

$ cat go.mod
module example.com/hello

go 1.24.13          # Go 1.26+ toolchains write "go 1.(N-1).0", e.g. go 1.26.0 with Go 1.27.x

$ go run .          # "." = the package in this directory
Hello, Go!

$ go build -o hello . && ls -lh hello && file hello && ./hello
-rwxr-xr-x 1 root root 2.2M hello
hello: ELF 64-bit LSB executable, x86-64, ... statically linked, ... with debug_info, not stripped
Hello, Go!
```

2.2 MB for "hello world" because the binary contains the **Go runtime** (scheduler, GC) and the used parts of the standard library. Nothing else is needed to run it. Check `ldd`-style dependencies: there are none.

### Example 3 — Depend on another module without publishing it ✅

Two modules side by side, `greet` (library) and `app` (uses it):

```go
// greet/greet.go
// Package greet builds greetings.
package greet

import "fmt"

// Hello returns a greeting for name.
func Hello(name string) string { return fmt.Sprintf("Hello, %s!", name) }
```

```go
// app/main.go
package main

import (
	"fmt"

	"example.com/greet"
)

func main() { fmt.Println(greet.Hello("Angular dev")) }
```

Without wiring, the toolchain tells you exactly what's wrong:

```bash
$ cd app && go run .
main.go:6:2: no required module provides package example.com/greet; to add it:
	go get example.com/greet
```

**Option A: `replace`** (a per-module, committed override; fine for short-lived dev, dangerous if left in a released module):

```bash
$ go mod edit -require=example.com/greet@v0.0.0 -replace=example.com/greet=../greet
$ cat go.mod
module example.com/app

go 1.24.13

require example.com/greet v0.0.0

replace example.com/greet => ../greet

$ go run .
Hello, Angular dev!
```

**Option B: a workspace** (`go.work`, *Go 1.18+*, local-only and typically **not** committed):

```bash
$ go mod edit -dropreplace=example.com/greet -droprequire=example.com/greet   # undo option A
$ cd .. && go work init ./greet ./app && cat go.work
go 1.24.13

use (
	./app
	./greet
)

$ cd app && go run .
Hello, Angular dev!
```

Prefer `go.work` for "I'm editing two modules at once" and keep `go.mod` clean. This is the closest analogue to npm workspaces / `npm link`.

### Example 4 — The compiler is strict, `vet` is stricter ✅

```go
package main

import (
	"fmt"
	"os"
)

func main() {
	x := 1
	fmt.Println("hi")
}
```

```bash
$ go build .
./main.go:5:2: "os" imported and not used
./main.go:9:2: declared and not used: x
```

Both are hard errors: no `--force`, no warning level. Now something that **compiles** but is wrong:

```go
package main

import "fmt"

func main() {
	n := 42
	fmt.Printf("count: %s\n", n)   // %s with an int
}
```

```bash
$ go build .            # succeeds: the compiler doesn't check format strings
$ go vet .
./main.go:7:2: fmt.Printf format %s has arg n of wrong type int
$ go test ./...         # `go test` runs a subset of vet checks, and fails the package
./main.go:7:2: fmt.Printf format %s has arg n of wrong type int
FAIL	example.com/vetdemo [build failed]
FAIL
```

Lesson: `go build` passing ≠ clean. CI should run `go vet ./...` (and tests).

### Example 5 — `gofmt` ✅

```bash
$ printf 'package main\nimport "fmt"\nfunc main(){\nfmt.Println( "x" )}\n' > f.go
$ gofmt -d f.go
--- f.go.orig
+++ f.go
@@ -1,4 +1,7 @@
 package main
+
 import "fmt"
-func main(){
-fmt.Println( "x" )}
+
+func main() {
+	fmt.Println("x")
+}
```

Useful forms: `gofmt -l .` lists unformatted files (CI check: it should print nothing), `gofmt -d` shows diffs, `gofmt -w` / `go fmt ./...` rewrites.

### Example 6 — Stamp a version and read build info ✅

```go
package main

import (
	"fmt"
	"runtime"
	"runtime/debug"
)

// Overridden at link time: -ldflags "-X main.version=1.2.3"
var version = "dev"

func main() {
	fmt.Println("version:", version)
	fmt.Println("go:", runtime.Version(), runtime.GOOS+"/"+runtime.GOARCH)
	if bi, ok := debug.ReadBuildInfo(); ok {
		for _, s := range bi.Settings {
			if s.Key == "vcs.revision" || s.Key == "vcs.modified" {
				fmt.Println(s.Key+":", s.Value)
			}
		}
	}
}
```

```bash
$ go run .
version: dev
go: go1.24.13 linux/amd64

$ go build -trimpath -ldflags "-s -w -X main.version=1.2.3" -o ver . && ./ver
version: 1.2.3
go: go1.24.13 linux/amd64
vcs.revision: 849eb474c4af20f6ef192b25a92b8adf603379d5
vcs.modified: false
```

- `-X` only sets **string** variables that are package-level and uninitialized-or-string-initialized.
- The VCS keys appear only for `go build` inside a git repo (not `go run`). Control with `-buildvcs=false`.
- `go version -m ./ver` prints the embedded module list and settings. This is a handy way to audit what's in a deployed binary.

### Example 7 — Cross-compilation ✅

```bash
$ GOOS=linux   GOARCH=arm64 CGO_ENABLED=0 go build -o ver-arm64 .
$ GOOS=windows GOARCH=amd64               go build -o ver.exe   .
$ GOOS=darwin  GOARCH=arm64               go build -o ver-darwin .

$ file ver-arm64 ver.exe ver-darwin
ver-arm64:  ELF 64-bit LSB executable, ARM aarch64, ... statically linked, ...
ver.exe:    PE32+ executable (console) x86-64, for MS Windows, ...
ver-darwin: Mach-O 64-bit arm64 executable, ...

$ go tool dist list | wc -l      # supported GOOS/GOARCH pairs
48
```

No cross toolchains, no Docker-buildx-QEMU, no CI matrix machines: for pure-Go code it's two env vars. (Cgo changes this; see topic 22.)

### Example 8 — Pin a dev tool per project (`tool` directive, Go 1.24+) ✅ / ⚠️

This is the Go answer to `devDependencies` + `npx`. The verified run below uses a local module so it works offline:

```bash
$ go mod edit -require=example.com/hellotool@v0.0.0 \
              -replace=example.com/hellotool=../tools/hello \
              -tool=example.com/hellotool/cmd/hellotool
$ go tool hellotool
hellotool v1 running as a pinned dev tool
```

With a real tool (⚠️ not executed; needs network):

```bash
go get -tool github.com/sqlc-dev/sqlc/cmd/sqlc@latest   # adds a `tool` line + require
go tool sqlc generate                                    # runs the pinned version
```

Everyone on the team (and CI) now runs the *same* tool version, recorded in `go.mod`. Note the caveat in "Pitfalls": a stray `go.work` can hide `tool` directives.

### Example 9 — Third-party dependency (⚠️ not executed)

```bash
$ go get github.com/go-chi/chi/v5@latest
go: added github.com/go-chi/chi/v5 v5.x.y      # version will differ

$ go mod tidy      # also removes anything you no longer import
```

Or write the import first, then let `go mod tidy` discover and add it. `go.mod` records the requirement, `go.sum` records hashes, and the source lands in the shared module cache, not your project.

### Example 10 — `./...`, `-o`, `install`, and the test cache ✅

```bash
$ ls cmd/
a  b                                    # two main packages

$ go build ./...                        # builds everything, but writes NO binaries
$ ls
cmd  go.mod                             # (nothing new)

$ go build -o bin/ ./cmd/...            # -o with a trailing slash → one binary per main package
$ ls bin
a  b

$ GOBIN=/tmp/lab/gobin go install ./cmd/...
$ ls /tmp/lab/gobin
a  b
```

```bash
$ go test ./...
ok  	example.com/multi	0.002s
$ go test ./...
ok  	example.com/multi	(cached)         # same inputs → cached result
$ go test -count=1 ./...
ok  	example.com/multi	0.001s           # force a re-run
```

---

## 5. Real-world scenario: a tiny Dockerized API for an Angular frontend

Goal: a service that exposes `GET /healthz` and `GET /api/version`, stamps its version at build time, shuts down gracefully on `SIGTERM` (what `docker stop` and Kubernetes send), and ships as a single static binary in a minimal image. (HTTP servers get their full treatment in topic 16; here we care about the *workflow*.)

**Layout**

```
svc/
├── go.mod
├── cmd/api/main.go
├── Dockerfile
├── Makefile
└── proxy.conf.json      # for the Angular dev server
```

**`cmd/api/main.go`** ✅

```go
// Command api is a tiny JSON service used to demonstrate the Go build/run/ship workflow.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"runtime"
	"syscall"
	"time"
)

// Set at link time: go build -ldflags "-X main.version=$(git describe --tags --always)"
var version = "dev"

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))

	addr := os.Getenv("ADDR")
	if addr == "" {
		addr = ":8080"
	}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	})
	mux.HandleFunc("GET /api/version", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]string{
			"version": version,
			"go":      runtime.Version(),
			"os":      runtime.GOOS,
			"arch":    runtime.GOARCH,
		})
	})

	srv := &http.Server{
		Addr:              addr,
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second, // never run a server without timeouts
	}

	// Cancel ctx on SIGINT (Ctrl+C) or SIGTERM (docker stop / Kubernetes).
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	go func() {
		logger.Info("listening", "addr", addr, "version", version)
		if err := srv.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
			logger.Error("server failed", "err", err)
			stop()
		}
	}()

	<-ctx.Done()
	logger.Info("shutting down")

	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil {
		logger.Error("graceful shutdown failed", "err", err)
		os.Exit(1)
	}
}
```

Notes: `"GET /healthz"` method+path patterns need **Go 1.22+**. `log/slog` is stdlib structured logging (Go 1.21+, topic 18). The mux replies `405` to non-GET requests automatically.

**Build and run** ✅

```bash
$ go vet ./...
$ CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -X main.version=v0.1.0" -o bin/api ./cmd/api
$ ls -lh bin/api
-rwxr-xr-x 1 root root 5.6M bin/api

$ ADDR=:18080 ./bin/api &
$ curl -si localhost:18080/healthz | head -1
HTTP/1.1 204 No Content
$ curl -s localhost:18080/api/version
{"arch":"amd64","go":"go1.24.13","os":"linux","version":"v0.1.0"}
$ curl -s -o /dev/null -w "%{http_code}\n" -X POST localhost:18080/healthz
405
$ kill -TERM %1
{"time":"...","level":"INFO","msg":"listening","addr":":18080","version":"v0.1.0"}
{"time":"...","level":"INFO","msg":"shutting down"}
```

**`Dockerfile`** ⚠️ (Docker not available in the sandbox)

```dockerfile
# syntax=docker/dockerfile:1

FROM golang:1.27 AS build
WORKDIR /src
# GOTOOLCHAIN=local: fail loudly if go.mod needs a newer Go than this image
# (instead of silently downloading a toolchain during the build).
ENV CGO_ENABLED=0 GOTOOLCHAIN=local

# Copy module files first so the dependency layer is cached until they change.
# (go.sum* tolerates a module that has no dependencies yet.)
COPY go.mod go.sum* ./
RUN go mod download

COPY . .
ARG VERSION=dev
RUN go build -trimpath -ldflags="-s -w -X main.version=${VERSION}" -o /out/api ./cmd/api

FROM gcr.io/distroless/static:nonroot
COPY --from=build /out/api /api
USER nonroot:nonroot
EXPOSE 8080
ENTRYPOINT ["/api"]
```

Compare with a Node image: no runtime, no `node_modules`, no shell. The final image is essentially "a kernel-facing binary + CA certs". `FROM scratch` works too, but distroless/static also carries CA certificates and timezone data, which real services need. Check the tags on Docker Hub / the distroless repo before pinning.

**`Makefile`** (Go has no `npm run`; `make` is the common answer; `just`/`task` are alternatives)

```makefile
VERSION ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)

.PHONY: run build test lint docker
run:
	go run ./cmd/api

build:
	CGO_ENABLED=0 go build -trimpath -ldflags="-s -w -X main.version=$(VERSION)" -o bin/api ./cmd/api

test:
	go test -race ./...

lint:
	test -z "$$(gofmt -l .)"
	go vet ./...

docker:
	docker build --build-arg VERSION=$(VERSION) -t orders-api:$(VERSION) .
```

**Angular dev server proxy**: no CORS setup needed during development. In `proxy.conf.json`:

```json
{
  "/api": { "target": "http://localhost:8080", "secure": false }
}
```

Run `ng serve --proxy-config proxy.conf.json`; the browser only talks to `:4200`, and `/api/*` is forwarded to Go. (CORS for production topologies: topic 16.)

**CI (GitHub Actions)** ⚠️ (sketch)

```yaml
steps:
  - uses: actions/checkout@v5
  - uses: actions/setup-go@v6
    with:
      go-version-file: go.mod      # single source of truth for the Go version
  - run: test -z "$(gofmt -l .)"
  - run: go vet ./...
  - run: go test -race ./...
  - run: go build ./...
```

Check the action versions when you set this up.

---

## 6. Under the hood

### What `go build` does

```
 source (.go)  ──►  package graph  ──►  compile each package ──►  link ──►  binary
                     (go list)          (cached as archives)     (adds runtime)
```

1. The `go` command resolves imports to directories (your module, the standard library in `GOROOT`, or the module cache).
2. It compiles packages **in dependency order, in parallel**, and stores results in the **build cache** (`go env GOCACHE`; content-addressed, so the key is the compiler version + flags + source hashes).
3. The linker combines the compiled packages plus the **runtime** (scheduler, GC, allocator) into one executable, discarding unreachable code.

Measured in the sandbox (Go 1.24.13, hello world): the program depends on **56 packages** (including the runtime and everything `fmt` needs). A **cold cache** build compiled 55 of them in **~8.7 s**; the **warm** rebuild compiled **0** and took **~0.06 s**. That's why Go builds feel instant after the first one, and why CI should cache `GOCACHE` and `GOMODCACHE` (`actions/setup-go` does this by default).

Peek at it yourself:

```bash
go build -x -o /dev/null .      # print every command the toolchain runs
go build -work .                # keep the temp work dir
go list -deps . | wc -l         # dependency count
go tool nm ./hello | head       # symbols in the binary
```

### Static vs dynamic linking (real gotcha, verified ✅)

Same `net/http` program, two builds:

```bash
$ CGO_ENABLED=1 go build -o api-cgo    ./cmd/api  && file api-cgo
api-cgo:    ELF 64-bit LSB executable, x86-64, ... dynamically linked, interpreter /lib64/ld-linux-x86-64...
$ CGO_ENABLED=0 go build -o api-static ./cmd/api  && file api-static
api-static: ELF 64-bit LSB executable, x86-64, ... statically linked, ...
```

With cgo on (the default when a C compiler is present), packages like `net` and `os/user` can link against the system libc. The result won't run in `scratch`/distroless-static or on a different libc (e.g. built on glibc, run on Alpine/musl). **For containers, set `CGO_ENABLED=0` unless you genuinely need C.** The trade-off: with cgo off, Go uses its pure-Go DNS resolver and user lookups. That's fine for almost everyone.

Related: the **race detector needs cgo** on most platforms, so `go test -race` requires a C toolchain and won't work with `CGO_ENABLED=0`.

### Minimal Version Selection (MVS)

npm solves "find the newest versions satisfying all the ranges", then freezes the answer in a lockfile. Go inverts this:

- Every `require` is a **minimum**.
- The build list picks, for each module, the **highest of the minimums** demanded anywhere in the graph.
- It never picks something newer than anyone asked for. Upgrades are explicit (`go get -u`).

```
app requires  B v1.2.0  and  C v1.0.0
C   requires  B v1.3.0
→ build uses  B v1.3.0     (even if B v1.9.0 exists)
```

Consequences: builds are reproducible from `go.mod` alone, no lockfile churn, and no "worked yesterday, broke today" from a fresh resolve. The price: you upgrade on purpose (`go get -u ./...`, `go list -m -u all` to see what's available), and you use `govulncheck` to learn what you *should* upgrade.

### Where dependencies come from and how they're verified

| Setting | Default | Role |
|---|---|---|
| `GOPROXY` | `https://proxy.golang.org,direct` | Where modules are fetched. The proxy caches and serves immutable copies; `direct` falls back to the VCS. Companies run private proxies (Athens, Artifactory). |
| `GOSUMDB` | `sum.golang.org` | Transparency log of module hashes; detects tampering. |
| `GOPRIVATE` | *(empty)* | Comma-separated patterns (e.g. `github.com/acme/*`) that skip the public proxy and checksum DB. **Set this for private repos.** |
| `GONOSUMDB`, `GONOPROXY` | derived from `GOPRIVATE` | Finer control. |
| `GOFLAGS=-mod=vendor` | | Build from `vendor/` instead of the cache. |

`go.sum` lines are `module version hash` (and a second line for the module's `go.mod`). They're what makes a compromised proxy detectable. If a downloaded module's hash doesn't match, the build stops. Private repos typically also need git credentials (`~/.netrc` or `git config url.<base>.insteadOf`).

**Vendoring** (`go mod vendor`): copies dependencies into `vendor/`; the toolchain then uses it automatically when it's consistent with `go.mod`. Use it for hermetic/offline builds or when policy demands it. Otherwise the module proxy + cache is simpler.

**The module cache is read-only** on purpose. Never edit files under `~/go/pkg/mod`; use `replace` or `go.work` to work on a dependency locally.

### Environment variables worth knowing

| Var | Purpose |
|---|---|
| `GOTOOLCHAIN` | Toolchain selection (§3.4). |
| `GOFLAGS` | Default flags for all `go` commands. |
| `GOENV` | Path of the file `go env -w` writes to. |
| `GOWORK` | Path to `go.work`, or `off` to disable workspaces. |
| `GOOS`/`GOARCH`/`CGO_ENABLED` | Target platform and cgo. |
| `GOCACHE`/`GOMODCACHE`/`GOBIN`/`GOPATH` | Cache and install locations. |
| `GODEBUG` | Runtime/toolchain compatibility switches. Go 1.27 now accepts `godebug` settings that were *removed* if they're set to their final default, and fails if set to an old value. |
| `GOMAXPROCS` | Parallelism for goroutines (topic 20). *Go 1.25+* the default respects container CPU limits. |

---

## 7. Common pitfalls & gotchas

1. **`go run main.go` with multiple files.** It only compiles the file(s) you list, so symbols from siblings are "undefined". Use `go run .`.
2. **`go build ./...` produces nothing** when building multiple packages (results are discarded; it's a compile check). Use `go build -o bin/ ./cmd/...` or `go install ./cmd/...` (✅ Example 10).
3. **Unused imports/variables fail the build.** Don't fight it: delete them, or use `_` (`import _ "pkg"` for side effects; `_ = x` to consciously discard). Editors with `gopls` + organize-imports on save handle this for you.
4. **Forgetting `go mod tidy`.** New imports won't resolve, and stale requirements linger. Run it before commits touching imports; in CI, fail if it produces a diff (`go mod tidy && git diff --exit-code go.mod go.sum`).
5. **Treating `go.sum` as a lockfile** (and deleting/ignoring it). Commit it. It's the tamper check.
6. **Leaving `replace => ../local` in a committed `go.mod`.** It breaks everyone else. Prefer `go.work` for local multi-module work.
7. **A stray `go.work` silently changes behavior.** During this guide's verification, `go tool hellotool` failed with `no such tool` until `GOWORK=off`, because a `go.work` in a **parent directory** put the command in workspace mode. If tools/deps behave strangely, run `go env GOWORK`.
8. **`go get` to install binaries.** That's obsolete; use `go install pkg@version`. `go get` edits `go.mod`.
9. **`go install` and `PATH`.** The binary goes to `$GOBIN` (default `~/go/bin`); if "command not found", add it to `PATH`.
10. **Building with cgo enabled, then running in `scratch`/Alpine.** "No such file or directory" for a file that exists is the dynamic loader (`ld-linux`) missing. Set `CGO_ENABLED=0`.
11. **Module path ≠ where the code lives.** If your module is `github.com/acme/x`, that must match the repo URL for others to `go get` it. Also `v2+` needs the `/v2` suffix in the module path *and* import paths.
12. **Cached test results (`(cached)`) hiding flakiness or env changes.** Use `go test -count=1` when tests depend on the outside world. Go tracks files and env vars the test reads, but not everything (databases, network).
13. **Old tutorials.** "Set GOPATH, put code in `src/`", `dep`, `glide`, `godep`, `go get -u` for tools, `GO111MODULE` juggling are pre-modules artifacts. If a guide mentions them, it's outdated.
14. **Assuming `go build` = "checked."** Vet catches classes of bugs the compiler doesn't (✅ Example 4). Run `go vet` and tests.
15. **Auto-toolchain surprises in CI/Docker.** With `GOTOOLCHAIN=auto` a mismatched image quietly downloads a compiler (slower, needs network, proxy/firewall issues). Decide deliberately (§3.4).

---

## 8. Best practices & idioms

- **Pin the Go version in one place** (the `go` line) and let CI read it (`go-version-file: go.mod`). Bump it deliberately with `go get go@…`.
- **Keep `go.mod`/`go.sum` tidy and committed.** CI check: `go mod tidy` yields no diff.
- **CI baseline:** `gofmt -l` (empty) → `go vet ./...` → `go test -race ./...` → `govulncheck ./...` → `go build ./...`. Add `staticcheck`/`golangci-lint` when you want more.
- **Reproducible builds:** `-trimpath`, `CGO_ENABLED=0`, pinned toolchain, dependencies from `go.mod` (or `vendor/`), version via `-ldflags -X`, from a clean checkout.
- **Version stamp everything you deploy** (`-X main.version=…` plus `debug.ReadBuildInfo`). It pays for itself the first incident.
- **Pin dev tools with `tool` directives** instead of "install these five things" READMEs.
- **Start with a flat layout**, add `cmd/` and `internal/` when there's a reason (multiple binaries, private code).
- **Let the editor do the boring work:** format on save, organize imports, `gopls` diagnostics.
- **Upgrade Go routinely.** Only two majors are supported; the compatibility promise makes it cheap. Run `go fix ./...` (1.26+) to adopt newer idioms and review the diff.
- **Distinguish rules from taste.** The toolchain enforces `internal/`, one-package-per-directory, and formatting. `pkg/`, `cmd/`, "clean architecture" folders are conventions, and there are reasonable projects on either side.

**When NOT to…**

- Don't use `replace` for anything you intend to release.
- Don't vendor "just because"; the proxy and checksum DB already give integrity and availability for most teams.
- Don't disable the checksum DB (`GOSUMDB=off`) globally. Use `GOPRIVATE` for private paths. (Toolchain downloads also fail verification with `GOSUMDB=off`.)
- Don't add heavyweight task runners before you need them; a 10-line Makefile is plenty.

---

## 9. Exercises

**1. (Easy) Environment tour.** Install Go, then print the values of `GOROOT`, `GOPATH`, `GOMODCACHE`, `GOCACHE`, `GOBIN`, `GOPROXY`, `GOTOOLCHAIN`, and `GOFLAGS`. Where would `go install` put a binary? Make sure `go`-installed tools are on your `PATH`.

**2. (Easy) Hello module.** Create a module, print a greeting with `go run .`, then build a binary named `hello`. Compare the size with and without `-ldflags "-s -w"`. What does `go version -m hello` show?

**3. (Medium) Packages and `internal/`.** Create a module with `cmd/app/main.go` and `internal/greet/greet.go`. Import `internal/greet` from `main`. Then make a *second* module that tries to import your `internal/greet`. What error do you get, and why is that useful?

**4. (Medium) Fix the broken project.** This program has three problems: an unused import, a `Printf` verb mismatch, and bad formatting. Using only `go fmt`, `go build`, `go vet`, and `go test`, find and fix all three, noting which command surfaced which problem.

```go
package main
import ("fmt"; "strings")
func main(){
  name := "gopher"
  fmt.Printf("hello %d\n", name)
}
```

**5. (Hard) Ship it.** For the service in §5 (or your own), write a `Makefile` with `run`, `build`, `test`, `lint`, and `docker` targets. Stamp the version from `git describe`. Cross-compile Linux/arm64 and Windows/amd64 binaries. Pin `staticcheck` (or another tool) using a `tool` directive and run it with `go tool`. Add a CI step that fails if `go mod tidy` would change anything.

<details>
<summary>Solutions</summary>

**1.**

```bash
go env GOROOT GOPATH GOMODCACHE GOCACHE GOBIN GOPROXY GOTOOLCHAIN GOFLAGS
```

`GOBIN` is empty by default, so `go install` uses `$GOPATH/bin` (`~/go/bin`). Add it to `PATH`: `export PATH="$PATH:$(go env GOPATH)/bin"`.

**2.**

```bash
mkdir hello && cd hello && go mod init example.com/hello
# write main.go from Example 1
go run .
go build -o hello . && ls -lh hello
go build -ldflags "-s -w" -o hello-small . && ls -lh hello-small   # noticeably smaller
go version -m hello    # Go version, module path, build flags (CGO_ENABLED, GOOS, GOARCH, ...)
```

**3.** Importing another module's `internal` package fails at compile time with an error like `use of internal package example.com/app/internal/greet not allowed`. This is compiler-enforced encapsulation: only code rooted at the parent of `internal/` can import it, so you can refactor internals without breaking external users.

**4.** Corrected program, with the commands that found each issue:

```go
package main

import "fmt"

func main() {
	name := "gopher"
	fmt.Printf("hello %s\n", name)
}
```

- Unused import `strings` → **`go build`** (`"strings" imported and not used`).
- `%d` with a string → passes `go build`, caught by **`go vet`** (and by `go test`, which runs a vet subset).
- Formatting → **`go fmt ./...`** (or `gofmt -l .` to list offenders).

**5.** Sketch:

```makefile
VERSION ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
LDFLAGS := -s -w -X main.version=$(VERSION)

.PHONY: run build build-all test lint tidy-check docker
run:        ; go run ./cmd/api
build:      ; CGO_ENABLED=0 go build -trimpath -ldflags "$(LDFLAGS)" -o bin/api ./cmd/api
build-all:
	GOOS=linux   GOARCH=arm64 CGO_ENABLED=0 go build -trimpath -ldflags "$(LDFLAGS)" -o bin/api-linux-arm64 ./cmd/api
	GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "$(LDFLAGS)" -o bin/api-windows-amd64.exe ./cmd/api
test:       ; go test -race ./...
lint:
	test -z "$$(gofmt -l .)"
	go vet ./...
	go tool staticcheck ./...
tidy-check:
	go mod tidy
	git diff --exit-code go.mod go.sum
docker:     ; docker build --build-arg VERSION=$(VERSION) -t api:$(VERSION) .
```

(Recipe lines must be indented with a **tab** in a real Makefile; the `target: ; cmd` one-liner form avoids that for single commands.) Pin the tool with `go get -tool honnef.co/go/tools/cmd/staticcheck@latest`, which adds a `tool` line to `go.mod`. `-race` needs cgo, so don't combine it with `CGO_ENABLED=0`.

</details>

---

## 10. Interview Q&A

### Basic

**Q1. What's the difference between a package and a module?**
A *package* is a directory of `.go` files that compile together and share a namespace (identified by an import path). A *module* is a collection of packages versioned together, defined by a `go.mod` file at its root. Modules are the unit of dependency management and versioning; packages are the unit of compilation and encapsulation.

**Q2. What do `go run`, `go build`, and `go install` do differently?**
`go run` compiles to a temporary location and executes (nothing kept). `go build` compiles and, for `main` packages, writes the binary in the current directory (or `-o`). `go install` compiles and places the binary in `$GOBIN` (default `$GOPATH/bin`); `go install pkg@version` installs a tool from anywhere without touching your `go.mod`.

**Q3. Is `go.sum` a lockfile?**
No. Exact versions are determined by `go.mod` (and Minimal Version Selection). `go.sum` stores cryptographic hashes of module content (and their `go.mod` files) so the toolchain can detect tampering or substituted content. You still commit it.

**Q4. What does this print / why does it fail?**

```go
package main

import (
	"fmt"
	"os"
)

func main() {
	count := 3
	fmt.Println("hello")
}
```

It doesn't build. The compiler reports `"os" imported and not used` and `declared and not used: count`. Go treats both as errors. (Fix: remove them, or assign to `_` if you truly need to discard.)

### Intermediate

**Q5. `go build ./...` succeeds but there's no binary. Why, and what do you do?**
When building multiple packages, `go build` discards the results (it's effectively a compile check). To get executables use `go build -o bin/ ./cmd/...` (trailing slash → a directory) or `go install ./cmd/...`. Building a single `main` package writes one binary.

**Q6. `go build` passes, but `go test ./...` fails with `[build failed]` and no test ran. What happened?**

```go
fmt.Printf("count: %s\n", 42)
```

`go test` runs a subset of `go vet` checks before running tests; the `printf` analyzer flags the `%s`/`int` mismatch, and a vet failure fails the package. `go build` doesn't run vet, so it compiles fine. Fix the format verb; run `go vet ./...` in CI too.

**Q7. How does Go decide which Go version to compile with?**
Since Go 1.21 the `go` line is a mandatory minimum and there's an optional `toolchain` line. With `GOTOOLCHAIN=auto` (default), if the installed `go` is older than what `go.mod` requires, it finds `goX.Y.Z` in `PATH` or downloads the toolchain (module `golang.org/toolchain`, verified via the checksum DB) and runs that. With `GOTOOLCHAIN=local` it refuses instead. The `go` line also determines language semantics for that module (e.g. loop-variable scoping from 1.22).

**Q8. `replace` vs `go.work`: when do you use each?**
`replace` is a `go.mod` directive, committed with the module, and only honored in the main module. It's suitable for pinning a fork or a temporary patch. `go.work` (Go 1.18+) is a local workspace file that overlays several modules for development without changing any `go.mod`; it's typically not committed. Use `go.work` for "I'm editing two modules at once".

### Advanced

**Q9. Explain Minimal Version Selection and how it differs from npm's approach.**
Each `require` states a *minimum* version. The build uses, for each module, the highest minimum required anywhere in the dependency graph, never a newer version that nobody asked for. So the result is a pure function of the `go.mod` files: no lockfile is needed for reproducibility, and adding a dependency can't silently upgrade unrelated ones. npm resolves the newest versions satisfying ranges and records the result in a lockfile. In Go, upgrading is always explicit (`go get -u`).

**Q10. Why might a binary built on your laptop fail on a `scratch` or Alpine container with "no such file or directory"?**
It was built with cgo enabled (default when a C compiler exists), so packages like `net` linked dynamically against glibc; the target lacks that loader/libc. Fix: `CGO_ENABLED=0` for a fully static binary (or build for the target libc if you need cgo). Verify with `file bin/api`.

**Q11. How would you make Go builds reproducible and auditable in CI?**
Pin the Go version via `go`/`toolchain` lines (and `GOTOOLCHAIN=local` with a matching image), commit `go.mod`/`go.sum` (optionally vendor), build with `-trimpath` and `CGO_ENABLED=0`, inject the version via `-ldflags -X`, run from a clean checkout, keep the checksum DB enabled (use `GOPRIVATE` for private modules), and inspect artifacts with `go version -m`. Add `go mod tidy` diff checks and `govulncheck`.

**Q12. Follow-up trap: "I deleted `go.sum` and rebuilt. Now my dependency versions changed, right?"**
No. Versions come from `go.mod`; `go.sum` holds only integrity hashes, so the same versions are fetched and the file is regenerated (`go mod tidy`/`go mod download`). What you lost is the *tamper check* for the first fetch: the toolchain would fall back on the checksum database (`GOSUMDB`) to validate. The right instinct is still: never delete it, commit it. (Also note that if `go.sum` is missing entries, builds in `-mod=readonly` mode, the default, fail with a "missing go.sum entry" error until you add them.)

---

## 11. Cheat sheet

**Daily loop**

```bash
go run ./cmd/api          # run
go fmt ./...              # format
go vet ./...              # static checks
go test ./...             # tests (cached; -count=1 to bypass; -race for races)
go build -o bin/api ./cmd/api
go mod tidy               # sync deps with imports
```

**Modules & toolchain**

| Task | Command |
|---|---|
| New module | `go mod init github.com/you/proj` |
| Add / upgrade dep | `go get pkg@v1.2.3` / `go get pkg@latest` / `go get -u ./...` |
| Remove unused / add missing | `go mod tidy` |
| Why is X here? | `go mod why -m X` |
| Outdated deps | `go list -m -u all` |
| Bump Go version | `go get go@1.27.1` |
| Use another toolchain once | `GOTOOLCHAIN=go1.26.2 go test ./...` |
| Pin a dev tool *(1.24+)* | `go get -tool pkg@latest` → `go tool <name>` |
| Install a binary | `go install pkg@version` |
| Local multi-module dev | `go work init ./a ./b` |
| Modernize code *(1.26+)* | `go fix ./...` |
| Docs in terminal | `go doc net/http.Server` |

**Build & ship**

| Goal | Flag / env |
|---|---|
| Static binary | `CGO_ENABLED=0` |
| Cross-compile | `GOOS=linux GOARCH=arm64` (`go tool dist list`) |
| Smaller binary | `-ldflags "-s -w"` |
| Reproducible paths | `-trimpath` |
| Stamp version | `-ldflags "-X main.version=1.2.3"` |
| Race detector | `-race` (needs cgo) |
| See what's inside | `go version -m ./bin/api` |

**Key env vars:** `GOTOOLCHAIN`, `GOFLAGS`, `GOPROXY`, `GOSUMDB`, `GOPRIVATE`, `GOWORK`, `GOOS`, `GOARCH`, `CGO_ENABLED`, `GOCACHE`, `GOMODCACHE`, `GOBIN`.

**Version feature map**

| Go | Relevant to this topic |
|---|---|
| 1.16 | Module mode default; `go install pkg@version` |
| 1.18 | Workspaces (`go.work`) |
| 1.21 | Toolchain management; `go` line is mandatory |
| 1.22 | `ServeMux` method/wildcard patterns; per-iteration loop variables (module `go ≥ 1.22`) |
| 1.24 | `tool` directive, `go get -tool`; `GODEBUG=toolchaintrace=1` |
| 1.25 | `ignore` directive; container-aware `GOMAXPROCS` |
| 1.26 | Revamped `go fix` (modernizers); `go mod init` writes `go 1.(N-1).0`; `go tool doc` removed (`go doc` instead) |
| 1.27 | `go doc pkg@version`, `-ex`; `go test` runs `stdversion` vet check by default; `go mod tidy` merges duplicate `require` blocks (module `go ≥ 1.27`); `bzr` support removed |

---

## 12. Next up

**02 — Types, Variables & Constants.** Now that you can build and run code, we'll cover what you're actually writing: zero values (no `undefined`), `:=` vs `var`, `iota`, explicit type conversion (no coercion), untyped constants, and shadowing. The strictness you just met in the compiler (unused variables, no implicit conversions) is the same philosophy, applied to the type system.