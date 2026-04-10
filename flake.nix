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
          # darwin では nixpkgs の tinycc が broken 指定されており、
          # moonbit-overlay の toolchains derivation が評価時に例外を投げる。
          # overrideAttrs の前段で評価を通すためのエスケープハッチ。
          config = {
            problems.handlers.tcc.broken = "ignore";
            # alt-ergo のライセンス "ocamlpro_nc" は nixpkgs 上 unfree 扱い。
            # 非商用用途（個人の検証タスク）の明示的許可。
            allowUnfreePredicate =
              pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "alt-ergo" ];
          };
        };

        # moon-patched toolchain を darwin 向けに補修する。
        # upstream の installPhase は「同梱 tcc を nixpkgs の tinycc へ差し替える」が、
        # darwin では tinycc が壊れているためビルドできない。
        # 我々は `moon prove` 用途であり MoonBit native backend を使わないので、
        # tarball 同梱の tcc をそのまま残す install phase に差し替える。
        toolchainsFixed =
          if pkgs.stdenv.isDarwin then
            pkgs.moonbit-bin.toolchains.latest.overrideAttrs (old: {
              buildInputs = builtins.filter (p: (p.pname or p.name or "") != "tcc") (old.buildInputs or [ ]);
              installPhase = ''
                runHook preInstall
                mkdir -p $out
                cp -a ./* $out/
                chmod +x $out/bin/* || true
                [ -f $out/bin/internal/tcc ] && chmod +x $out/bin/internal/tcc || true
                runHook postInstall
              '';
            })
          else
            pkgs.moonbit-bin.toolchains.latest;

        # 公式の moonbit bundle は symlinkJoin(toolchains + core) + core bundle 実行。
        # toolchains を差し替えたいだけなので paths のみ override する。
        moonbit = pkgs.moonbit-bin.moonbit.latest.overrideAttrs (_old: {
          paths = [
            toolchainsFixed
            pkgs.moonbit-bin.core.latest
          ];
        });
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
            [try_mbtp] opam がまだ初期化されていません。初回セットアップ:
                just setup-why3
            EOS
            fi

            echo "[try_mbtp] moonbit=${moonbit} (use 'just --list' for tasks)"
          '';
        };
      }
    );
}
