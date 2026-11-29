# OP-TEE

[English](README.md)

[OP-TEE OS](https://github.com/OP-TEE/optee_os) を BL32 としてビルドします。`optee/upstream` を 4.11.0 リリースに固定し、`tegra210` プラットフォームは `optee/patches` のパッチで追加しています。実機ではまだ一度も動かしていません。

## ビルド

```sh
./build/build-all.sh -t optee
```

ビルドすると `tee-raw.bin`、`bl31-optee.bin`、`optee.dtbo` の 3 つができあがります。`optee.dtbo` は `/firmware/optee` ノードを足し、共有メモリを Linux の管理から外すためのオーバーレイです。

## メモリ

OP-TEE が使うのは、BL31 の後ろに残った TZDRAM、つまり `0xFF840000` からの 7.75 MiB です。先頭 2 MiB にコアが入り、残りはトラステッドアプリケーションの領域になります。

4.9 カーネルの OP-TEE ドライバは、予約済みの共有メモリ領域がないと probe しません。そこで既定では `0xF0000000` からの 2 MiB を確保しており、場所は `build-all.sh` か `optee/build.sh` の `-s` と `-z` で変えられます。ただし、この領域を実機の他の何かが使っていないかは、まだ確かめていません。

## Linux

`optee/linux` では、ドライバを組み込んだ switchroot の L4T カーネルをビルドします。`kernel-4.9`、`nvidia`、`nvgpu` は switchroot のビルドスクリプトが取ってくるツリーと同じもので、theofficialgman の `linux-dev` ブランチと switchroot の nvgpu `linux-3.4.0-r32.5` を使っています。カーネルの Makefile が `../nvidia` と `../nvgpu` を見に行くので、3 つは同じ階層に並べてあります。4.9 のツリーには Linaro がバックポートした TEE サブシステムと OP-TEE ドライバが最初から入っているため、`optee/linux/patches` のパッチは `tegra_linux_defconfig` で `CONFIG_TEE` と `CONFIG_OPTEE` を有効にするだけのものです。

```sh
git submodule update --init optee/linux/kernel-4.9 optee/linux/nvidia optee/linux/nvgpu
./optee/linux/build.sh
```

ビルドが終わると `build/out` に `uImage` と `linux-modules.tar.gz` ができます。`uImage` を switchroot のエントリのディレクトリへコピーし、モジュールをルートファイルシステムの `/lib` に展開したうえで、エントリの `dtb_overlays` に `optee` を足せば、U-Boot が `overlays/optee.dtbo` を適用します。switchroot は Linaro GCC 7.5 でカーネルをビルドしていますが、Linaro はもう配布していません。そこで nixpkgs のクロス gcc を使い、gcc 7 になかった警告だけはエラー扱いをやめています。ドライバが probe するとカーネルログに `optee: initialized driver` が出ます。`tee-supplicant` は Ubuntu 24.04 のパッケージ (`optee-client` 4.1.0) で入れられます。
