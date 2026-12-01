{
  description = "try_mbtp – MoonBit + Why3 (via opam) development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    moonbit-overlay.url = "github:moonbit-community/moonbit-overlay";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
      moonbit-overlay,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ moonbit-overlay.overlays.default ];
          config = {
            # alt-ergo のライセンス "ocamlpro_nc" は nixpkgs 上 unfree 扱い。
            # 非商用用途（個人の検証タスク）の明示的許可。
            allowUnfreePredicate =
              pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "alt-ergo" ];
          };
        };

        moonbit = pkgs.moonbit-bin.latest;
      in
      {
        packages = {
          inherit moonbit;
          default = moonbit;
        };

        devShells.default = pkgs.mkShell {
          packages = [
            moonbit

            # OPAM と OCaml ビルド依存
            pkgs.opam
            pkgs.gnumake
            pkgs.m4
            pkgs.gmp # zarith (why3 依存) が必要とする
            pkgs.zlib
            pkgs.pkg-config
            pkgs.unzip
            pkgs.rsync
            # C コンパイラは mkShell 既定の stdenv.cc (wrapper 付き) に任せる。
            # pkgs.gcc を明示的に加えると wrapper なしの実 gcc が優先され、
            # NIX_CFLAGS_COMPILE / SDKROOT を読まなくなるため追加しない。
          ]
          ++ pkgs.lib.optionals pkgs.stdenv.isDarwin [
            # darwin: opam 経由で入れる dune の fsevents バインディングが
            # CoreFoundation / CoreServices を要求する。
            pkgs.apple-sdk
          ]
          ++ [
            # why3 が detect する SMT ソルバ
            pkgs.z3
            pkgs.alt-ergo
            pkgs.cvc5

            # タスクランナ
            pkgs.just
          ];

          shellHook = ''
            export OPAMROOT="$PWD/.opam"
            export MOON_HOME="${moonbit}"

            if [ -d "$OPAMROOT" ] && opam var --root="$OPAMROOT" root >/dev/null 2>&1; then
              eval "$(opam env --root="$OPAMROOT" --set-root --set-switch 2>/dev/null || true)"
            else
              cat <<'EOS'
            [try_mbtp] Optional standalone Why3 setup:
                just setup-why3
            EOS
            fi

            echo "[try_mbtp] moonbit=${moonbit} (use 'just --list' for tasks)"
          '';
        };
      }
    );
}
