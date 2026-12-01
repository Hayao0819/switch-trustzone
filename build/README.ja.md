# ビルドツール

[English](README.md)

スクリプトは Bash 5 で動きます。オプションは `-h` で確認してください。

## ビルド

```sh
./trusty/sync.sh
./build/build-all.sh
```

OP-TEE をビルドするときは `build-all.sh` に `-t optee` を付けます。TF-A v2.16 でビルドするときは `./tf-a/build.sh -b upstream` を使います。

`build/env.sh` の `TZDRAM_SIZE` を変えるときは、hekate の `TZDRAM_SIZE_CFG` も同じ値にしてください。

Nix でもビルドできます。

```sh
nix build .#bl31-trusty
nix build .#image-trusty --override-input lk "path:$PWD/build/out"
nix build .#image-optee
nix build .#hekate
```

## パッチの更新

パッチを当てた submodule でコミットを編集し、パッチファイルに書き戻します。

```sh
./build/refresh-patches.sh tf-a
./build/refresh-patches.sh -b upstream tf-a
```

コミットを足したり件名を変えたりしたときは、`-d` で書き出し先のサブディレクトリを指定してください。

submodule にパッチファイルと食い違うコミットがあると、ビルドスクリプトは止まります。パッチファイルからやり直すときは `./build/apply-patches.sh` を実行してください。

## 検査

```sh
nix fmt
nix flake check
```
