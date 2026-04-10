# mizchi/try_mbtp

MoonBit の `moon prove` (Why3 + SMT) を Nix で再現可能にセットアップした実験リポジトリ。

`abs : Int -> Int` を題材に `proof_ensure` の事後条件を Z3 / CVC5 で自動証明する最小例を含んでいる。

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

## 要件

- [Nix](https://nixos.org/download) (フレーク対応)
- macOS (Apple Silicon / Intel) または Linux
- GitHub から clone できる `gh` / `git`

Nix 以外のツール (moonbit, opam, why3, z3, alt-ergo, cvc5, just) はすべて `nix develop` 経由で供給されるので事前インストール不要。

## セットアップ

```bash
# 1. clone
ghq get mizchi/try_mbtp
cd ~/ghq/github.com/mizchi/try_mbtp

# 2. dev shell に入る (moonbit + opam + SMT ソルバが揃う)
#    --impure は alt-ergo の unfree ライセンスを許可するため
nix develop --impure

# 3. 初回のみ: opam で why3 1.7.2 をビルドしてソルバを登録
just setup-why3
```

`just setup-why3` は以下を行う:

1. プロジェクトローカルな `./.opam` (gitignore 済み) を初期化
2. OCaml 4.14.2 の switch `try_mbtp` を作成
3. `why3.1.7.2` + `zarith` を opam 経由でビルド/インストール
4. `why3 config detect` で Nix が供給する Z3 / Alt-Ergo / CVC5 を登録

## よく使うタスク

```bash
just              # タスク一覧
just check        # moon check
just test         # moon test
just fmt          # moon fmt
just prove        # moon prove (why3 + SMT ソルバ)
just why3-detect  # 登録済みソルバの確認
just clean-opam   # .opam を丸ごと破棄 (setup-why3 からやり直し)
```

### `just prove` の出力例

```
mizchi/try_mbtp
  Succeeded: 2 goals proved

Summary:
  1 of 1 packages proved
  2 goals proved
```

証明の詳細は `_build/verif/try_mbtp.proof.json` と `_build/verif/.why3harness/*/why3session.xml` に残る。後者には各 goal に対して Z3 / Alt-Ergo / CVC5 がどう応答したか (`valid` / `unknown` / `highfailure` と step 数) が記録されている。

## Nix フレーク構成

`flake.nix` が提供するもの:

- `devShells.default` — 開発シェル (上述)
- `packages.moonbit` — `moonbit-community/moonbit-overlay` の `moonbit_latest` を darwin 向けに補修したもの

darwin 向けの工夫:

| 罠 | 対処 |
|---|---|
| `moonbit-bin.toolchains` が nixpkgs の `tinycc` を参照するが、darwin で `tinycc` は `broken` | `toolchains.latest` を `overrideAttrs` し、tarball 同梱の tcc をそのまま使う install phase に差し替え |
| `alt-ergo` が `ocamlpro_nc` ライセンスで nixpkgs 上 unfree | `config.allowUnfreePredicate` で alt-ergo だけ許可 |
| `dune` の `fsevents` スタブが `CoreFoundation` を要求 | `pkgs.apple-sdk` を devShell に追加 |
| `pkgs.gcc` を入れると wrapper なしの実 gcc が優先され `SDKROOT` が無視される | `pkgs.gcc` を devShell に含めず `stdenv.cc` (clang-wrapper) 既定に任せる |

## プロジェクトレイアウト

```
try_mbtp/
├── flake.nix                  # Nix dev 環境定義
├── flake.lock
├── justfile                   # タスクランナ
├── moon.mod.json              # mizchi/try_mbtp
├── moon.pkg                   # proof-enabled: true
├── try_mbtp.mbt               # 本体 (abs with proof_ensure)
├── try_mbtp_test.mbt          # blackbox テスト枠
├── try_mbtp_wbtest.mbt        # whitebox テスト枠
├── cmd/main/                  # ランナブル (Hello のみ)
├── .githooks/pre-commit       # moon check (手動で core.hooksPath 設定)
└── .github/workflows/         # Copilot setup steps
```

> 補足: ルートパッケージのソースを `try_mbtp.mbt` と命名している理由は、`mbtp_test.mbt` のような `_test.mbt` で終わるファイル名は moon が blackbox テストファイルと解釈して `moon prove` の入力から除外してしまうため。

## 既知の制約

- `moon prove` が書き出す why3 config には **Nix store 内のソルバ絶対パス** が埋め込まれる。ソルバのバージョンが変わると古い config が無効になるので `rm -rf _build` で再生成する。
- opam switch は OCaml バイナリに絶対パスを焼き込むため、**プロジェクトディレクトリを `mv` したら** `just clean-opam && just setup-why3` が必要。
- Why3 1.7.2 が期待するソルババージョンと nixpkgs 提供バージョンがずれている (Z3: want 4.12.x, got 4.15.8 など) ため、`why3 config detect` で "unrecognized version" 警告が出る。実用上は Z3 と CVC5 で `abs` の線形不等式は問題なく discharge されている。
