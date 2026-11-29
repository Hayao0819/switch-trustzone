# Trusted Firmware-A

[English](README.md)

既定のビルド対象は、実機で確認済みの CTCaer の Tegra210 フォーク (`ed2ef6be`) です。TF-A v2.16 のほうは、上流が v2.15 で削除した Tegra210 を、`plat/nvidia/tegra` をフォークの v2.6 時点へ戻すことで復元しています。ビルドが通ることしか確かめていません。

## ビルド

```sh
./tf-a/build.sh
```

TF-A v2.16 を使うときは `-b upstream` を付けます。ディスパッチャは `-t trusty` と `-t optee` で切り替えられます。
