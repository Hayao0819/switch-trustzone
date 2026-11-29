# hekate

[English](README.md)

[CTCaer/hekate](https://github.com/CTCaer/hekate) v6.5.5 がベースです。第二段の hekate は 8 MiB の TZDRAM と専用のメニューを使うので、1 MiB 前提の既存エントリと同じ SD カードに同居できます。SC7 サスペンドに必要な SECFW カーブアウトには手を付けていません。

## ビルド

```sh
./hekate/build.sh
```

パッチで makefile を書き換え、`PATH` 上の `arm-none-eabi-gcc`、`objcopy`、`strip` を直接呼ぶようにしています。これらは `nix develop` で Arm GNU Toolchain から入ります。別のプレフィックスを使う場合は `-c` で指定してください。

このツールチェーンでビルドしたものは、まだ実機で起動していません。
