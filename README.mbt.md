# mizchi/try_mbtp

A minimal playground that wires up MoonBit's `moon prove` (Why3 + SMT solvers) behind a reproducible Nix flake.

It ships a tiny example — `abs : Int -> Int` with two `proof_ensure` postconditions that Z3 / CVC5 discharge automatically.

```moonbit
pub fn abs(
  x : Int,
) -> Int where {
  proof_ensure: result => result >= 0,
  proof_ensure: result => result == x || result == -x,
} {
  if x >= 0 { x } else { -x }
}
```

## Requirements

- [Nix](https://nixos.org/download) with flakes enabled
- macOS (Apple Silicon / Intel) or Linux
- `git` / `gh` to clone

Every other tool (moonbit, opam, why3, z3, alt-ergo, cvc5, just) is provided by `nix develop`, so nothing else needs to be installed on the host.

## Getting started

```bash
# 1. clone
ghq get mizchi/try_mbtp
cd ~/ghq/github.com/mizchi/try_mbtp

# 2. enter the dev shell (moonbit + opam + SMT solvers)
#    --impure is required to honor config.allowUnfreePredicate for alt-ergo
nix develop --impure

# 3. first-time only: build Why3 1.7.2 via opam and register the solvers
just setup-why3
```

`just setup-why3` performs:

1. Initialize a project-local `./.opam` (git-ignored)
2. Create an OCaml 4.14.2 switch named `try_mbtp`
3. `opam install why3.1.7.2 zarith`
4. `why3 config detect` so Why3 picks up the Nix-provided Z3 / Alt-Ergo / CVC5

## Common tasks

```bash
just              # list tasks
just check        # moon check
just test         # moon test
just fmt          # moon fmt
just prove        # moon prove (why3 + SMT solvers)
just why3-detect  # show the solvers why3 knows about
just clean-opam   # wipe .opam and start over
```

### Expected `just prove` output

```
mizchi/try_mbtp
  Succeeded: 2 goals proved

Summary:
  1 of 1 packages proved
  2 goals proved
```

Proof artifacts land in `_build/verif/try_mbtp.proof.json` and `_build/verif/.why3harness/*/why3session.xml`. The session XML records, per goal, which solver was tried and how it replied (`valid` / `unknown` / `highfailure`, plus step counts) — useful when you want to confirm a solver really discharged a goal instead of trusting a top-line summary.

## Nix flake layout

`flake.nix` exposes:

- `devShells.default` — the dev shell described above
- `packages.moonbit` — `moonbit_latest` from `moonbit-community/moonbit-overlay`, patched for darwin

Darwin-specific workarounds (with the reasoning baked into `flake.nix` as comments):

| Problem | Fix |
|---|---|
| `moonbit-bin.toolchains` symlinks nixpkgs `tinycc`, but nixpkgs marks `tinycc` as broken on darwin | `overrideAttrs` the `toolchains.latest` derivation and keep the tarball-bundled tcc in the install phase |
| `alt-ergo` is flagged unfree in nixpkgs (`ocamlpro_nc` license) | Whitelist it via `config.allowUnfreePredicate` |
| `dune`'s `fsevents` stubs need `CoreFoundation` | Add `pkgs.apple-sdk` to the dev shell on darwin |
| Adding `pkgs.gcc` masks `stdenv.cc` and drops the `NIX_CFLAGS_COMPILE` / `SDKROOT` wiring needed for the SDK | Leave the C compiler to the default `stdenv.cc` (clang-wrapper); do not add `pkgs.gcc` |

## Project layout

```
try_mbtp/
├── flake.nix                  # Nix dev environment definition
├── flake.lock
├── justfile                   # task runner
├── moon.mod.json              # mizchi/try_mbtp
├── moon.pkg                   # proof-enabled: true
├── try_mbtp.mbt               # library code (abs with proof_ensure)
├── try_mbtp_test.mbt          # blackbox test placeholder
├── try_mbtp_wbtest.mbt        # whitebox test placeholder
├── cmd/main/                  # runnable (just prints "Hello")
├── .githooks/pre-commit       # moon check (opt-in via core.hooksPath)
└── .github/workflows/         # Copilot setup steps
```

> The root library file is named `try_mbtp.mbt` rather than `mbtp_test.mbt` on purpose: any file that ends with `_test.mbt` is treated by moon as a blackbox test file and is silently excluded from `moon prove`'s inputs.

## Known caveats

- The `why3.conf` that `moon prove` generates embeds **absolute Nix store paths** for the solver binaries. When solver versions change, the cached config in `_build/verif/` goes stale — run `rm -rf _build` to regenerate it.
- Opam bakes absolute paths into its OCaml binaries. If you `mv` the project directory, the switch breaks — run `just clean-opam && just setup-why3` to rebuild it at the new path.
- The solver versions in nixpkgs are newer than what Why3 1.7.2 recognizes (Z3 wants `4.12.x`, gets `4.15.8`; similar for Alt-Ergo and CVC5), so `why3 config detect` emits "unrecognized version" warnings. In practice Z3 and CVC5 still discharge `abs`'s linear integer postconditions without trouble; Alt-Ergo is a no-op on this workload.
