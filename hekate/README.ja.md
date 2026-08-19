# hekate

[English](README.md)

ベースは [CTCaer/hekate](https://github.com/CTCaer/hekate) v6.5.3 です。第二段の hekate は 8 MiB の TZDRAM と専用のメニューを使うため、1 MiB の既存エントリと同じ SD カードに置けます。SC7 サスペンドに必要な SECFW カーブアウトは残しています。

devkitARM でビルドします。

```sh
./hekate/build.sh
```
