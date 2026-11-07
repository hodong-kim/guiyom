# guiyom

Guiyom is a GUI toolkit implemented in Ada.

Development of Guiyom began in 2021.
Earlier versions of the project were developed in C before the current Ada
implementation.

The repository contains source code, build configuration, C language bindings,
documentation, and test infrastructure.

## Project Requirements

Before modifying the project, the documents in the `docs/` directory MUST be
thoroughly understood.

The `docs/` directory defines:

- architectural boundaries
- runtime invariants
- failure model
- repository structure policies
- coding style conventions

All changes must preserve the documented invariants and comply with the project
policies.

The documented architecture and policies are treated as the current reference,
but they may change as the project evolves.

If existing documentation conflicts with a required architectural change, the
related documentation shall be updated together with the code change.

## Architecture Requirements

Guiyom differs from conventional GUI toolkits and includes distinctive
architectural technologies.

Before working with the source code, contributors MUST review and understand
the architecture specification files in the project root `docs/` directory.

In particular, code changes and design decisions MUST be made only after
understanding the following architectural distinctions:

- non-blocking snapshot recovery
- thread-safe GUI logical state access
- main-loop-ownership-independent GUI architecture

## HiDPI Support

The minimum HiDPI capability defined by
`docs/architecture/hidpi-model.md` is currently claimed only for the XCB
Display backend.  XCB derives each Surface's effective scale from the
screen-specific XSETTINGS manager.  Independent per-output scaling inside one
X screen is not claimed.

Commit `edd8fc9` passed the full regression suite on
`x86_64-unknown-freebsd15.1`: 61 suites, 355 cases, and 1,800 assertions with
no failures, errors, or diagnostics.  Live Xfce scale changes, including scale
changes while resizing and pointer input, were also validated.

Android, Cocoa, DRM, Wayland, and Windows do not currently claim the minimum
HiDPI capability.  A backend must publish coherent Surface configuration and
pass the applicable minimum-capability validation before such a claim is made.

## Standalone and Embedded Execution

Guiyom has no application-loop owner. The maintained demo and tests use the
executable-only `run_standalone` helper under `tools/standalone`: on macOS it
keeps AppKit on the process main thread while a scoped Ada task runs the body;
on other targets it calls the body directly. This helper is outside the Guiyom
library and SDK. The body finalizes its Sessions before returning.

An embedding host already running AppKit retains its loop and performs blocking
Guiyom lifecycle work in another execution flow while continuing main-thread
dispatch. See [the native execution contract](docs/architecture/runtime-model.md#cocoa-host-execution).

## Ada Style Requirements

Ada code MUST comply with `docs/style-guide.md`.

## Testing Requirements

Tests and defect reproductions MUST comply with `TESTING-POLICY.md`.

## Build Targets

The build system separates generated artifacts by target and profile:

```text
build/gen/<target>
build/obj/<target>/<profile>/{objects,c-runtime-*,aggregate-*,demo,tests}
build/c-api/obj/<target>/<profile>/<variant>
build/c-api/lib/<target>/<profile>/<variant>
build/lib/<target>/<profile>
build/bin/<target>/<profile>
build/skia/lib/<target>/<profile>
```

Use `TARGET` to select the toolchain target triple:

```sh
rake info TARGET=x86_64-linux-gnu
rake build TARGET=x86_64-linux-musl
rake build TARGET=x86_64-unknown-freebsd PROFILE=debug
```

Linux libc variants are separate ABI targets. For example,
`x86_64-linux-gnu` and `x86_64-linux-musl` are not native-compatible and must
not share pkg-config results, Skia system include paths, probe artifacts, or
compiled objects.

For non-Windows non-native targets, pass target sysroot, compiler, and
library flags explicitly through environment variables. Skia-specific cross
build variables are:

```text
GUIYOM_SKIA_TARGET
GUIYOM_SKIA_SYSROOT
GUIYOM_SKIA_CC
GUIYOM_SKIA_CXX
GUIYOM_SKIA_SYSTEM_PREFIX
GUIYOM_SKIA_EXTRA_ASMFLAGS
GUIYOM_SKIA_EXTRA_CFLAGS
GUIYOM_SKIA_EXTRA_CXXFLAGS
GUIYOM_SKIA_EXTRA_LDFLAGS
```

`GUIYOM_SKIA_TARGET` defaults to `TARGET` for non-Windows non-native builds.
`GUIYOM_SKIA_CXX` selects the shared C++ compiler for both Skia and
`src/bindings/skia/skia-bindings.cpp`; non-native non-Windows builds require
it. Native Linux and FreeBSD default to the active GPRbuild/GPRconfig C++ driver,
while native macOS defaults to `clang++`. Rake passes target/sysroot and Skia
extra C++ switches to both sides of that ABI boundary.

For a native macOS build, `GUIYOM_SKIA_SYSTEM_PREFIX` overrides the package
manager root passed to the downstream Skia system-dependency patch. When it is
unset and Homebrew is available, Rake uses `brew --prefix`. ICU and HarfBuzz
search paths come from `pkgconf`/`pkg-config` metadata rather than hard-coded
package-specific include directories in the Skia patch.

Windows Skia uses its upstream MSVC-compatible toolchain model instead:

```text
GUIYOM_SKIA_WIN_VC
GUIYOM_SKIA_WIN_SDK
GUIYOM_SKIA_CLANG_WIN
```

These identify the Visual C++ tree, Windows SDK tree, and LLVM installation
containing `clang-cl` and `lld-link`. Package flags for Guiyom's own C sources
are supplied separately with `GUIYOM_PKG_CFLAGS` and `GUIYOM_PKG_LDFLAGS`.

The GPR project ownership and aggregation rules are documented in
`docs/build-system.md`.

## Author

Hodong Kim <hodong@nimfsoft.com>
