# ビルドツール

[English](README.md)

各スクリプトは Bash 5 向けです。

## ビルド

```sh
./trusty/sync.sh
./build/build-all.sh
```

`build/env.sh` の `TZDRAM_SIZE` は、hekate の `TZDRAM_SIZE_CFG` と同じ値にしてください。

Nix では次のコマンドで TF-A をビルドします。

```sh
nix build .#bl31
nix build .#image --override-input lk "path:$PWD/build/out"
```

flake の TF-A ソースは、`tf-a/fork` と同じリビジョンに固定されています。TF-A v2.14 は `TFA_BASE=upstream ./tf-a/build.sh` でビルドできます。

## パッチの更新

パッチを直すときは、適用後の submodule でコミットを編集してからパッチ一式を生成し直します。

```sh
./build/refresh-patches.sh tf-a
```

このコマンドは、対象コンポーネントの既存パッチをすべて置き換えます。TF-A のパッチ生成元は `tf-a/fork` です。

## 検査

```sh
nix fmt
nix flake check
```
