# ビルドツール

[English](README.md)

各スクリプトは Bash 5 向けで、`-h` を付けるとオプションの一覧が出ます。

## ビルド

```sh
./trusty/sync.sh
./build/build-all.sh
```

OP-TEE をビルドするなら、`build-all.sh` に `-t optee` を付けます。

`build/env.sh` の `TZDRAM_SIZE` は、hekate の `TZDRAM_SIZE_CFG` と同じ値にしてください。

Nix を使う場合は、次のコマンドでビルドできます。

```sh
nix build .#bl31-trusty
nix build .#image-trusty --override-input lk "path:$PWD/build/out"
nix build .#image-optee
nix build .#hekate
```

flake のソースは `tf-a/fork`、`optee/upstream`、`hekate/upstream` と同じリビジョンに固定してあります。試験的な TF-A v2.16 を使うときは、`./tf-a/build.sh -b upstream` でビルドします。

## パッチの更新

各コンポーネントのパッチは `patches/` の下に内容ごとのサブディレクトリに分けてあり、サブディレクトリ名の順に当たります。シリーズが 1 つしかない OP-TEE と L4T カーネルは、`patches/` に直接置いています。名前が `-fork` か `-upstream` で終わるサブディレクトリはその TF-A ベースでだけ使い、`tf-a/patches/00-rewind-upstream` はフォークのコミットを upstream の TF-A に積み直す前に当てます。

パッチを直すときは、パッチを当てた後の submodule でコミットを編集し、パッチファイルに書き戻します。

```sh
./build/refresh-patches.sh tf-a
./build/refresh-patches.sh -b upstream tf-a
```

コミットは同じ件名のパッチがあるサブディレクトリに戻るので、件名を変えたりコミットを足したりしたときは `-d` で行き先のサブディレクトリを指定してください。TF-A では `-upstream` のサブディレクトリを `tf-a/upstream` から、それ以外を `tf-a/fork` から書き出します。

ビルドスクリプトがパッチを当てるのは、submodule がピン留めしたコミットのままのときだけです。パッチファイルと食い違うコミットがあればリセットせずに止まるため、パッチファイルからやり直したいときは `./build/apply-patches.sh` を実行してください。

## 検査

```sh
nix fmt
nix flake check
```
