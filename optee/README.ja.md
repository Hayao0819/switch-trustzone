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
