set shell := ["bash", "-cu"]

# プロジェクトローカルに opam を閉じ込める
export OPAMROOT := justfile_directory() + "/.opam"
# why3 1.7.2 と互換性の高い OCaml バージョン
ocaml_version := "4.14.2"
why3_version := "1.7.2"

default:
    @just --list

# 初回だけ実行: opam 初期化 → ローカル switch 作成 → why3 インストール → detect
setup-why3:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ ! -d "$OPAMROOT" ]; then
      opam init --bare --no-setup --disable-sandboxing -y
    fi
    if ! opam switch list --short 2>/dev/null | grep -qx 'try_mbtp'; then
      opam switch create try_mbtp ocaml-base-compiler.{{ocaml_version}} -y
    fi
    eval "$(opam env --switch=try_mbtp --set-switch)"
    opam install -y why3.{{why3_version}} zarith
    # nix 経由で供給した z3 / alt-ergo / cvc5 を why3 に登録
    why3 config detect
    echo "[setup-why3] done. 'just prove' でプロジェクトを検証できます。"

# 使い捨ての opam 状態を消す
clean-opam:
    rm -rf "$OPAMROOT"

# opam switch を有効化した状態で任意コマンドを実行
with-opam *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    eval "$(opam env --switch=try_mbtp --set-switch)"
    exec {{ARGS}}

check:
    moon check

test:
    moon test

fmt:
    moon fmt

# why3 を有効化してから moon prove
prove:
    #!/usr/bin/env bash
    set -euo pipefail
    eval "$(opam env --switch=try_mbtp --set-switch)"
    moon prove

# why3 が参照しているソルバ一覧を確認
why3-detect:
    #!/usr/bin/env bash
    set -euo pipefail
    eval "$(opam env --switch=try_mbtp --set-switch)"
    why3 config detect
    why3 config show
