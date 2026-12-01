# switch-trustzone

[English](README.md)

Erista Tegra X1 を搭載した Nintendo Switch で、Trusted Firmware-A を EL3 に、[Google Trusty](https://source.android.com/docs/security/features/trusty) か [OP-TEE OS](https://github.com/OP-TEE/optee_os) を BL32 に置いて switchroot L4T Ubuntu を起動します。

## デモとドキュメント

[デモ](demo/) を用いることで Ubuntu から動作確認を行えます。

未対策の Erista で動作確認しています。[OP-TEE](optee/)は現在非常に実験的です。

[エミュレータ](emulator/) では、Tegra X1 を模した QEMU 上で TF-A と OP-TEE の起動を確かめられます。`./build/start_emulator_optee.sh` を実行すると、必要なものをビルドしてその上で Ubuntu を起動します。

詳細は [構成](docs/architecture.ja.md) を参照ください。

## 前提

- hekate のペイロードを起動できる Nintendo Switch (Erista Tegra X1)
- SD カードに導入済みの hekate と switchroot L4T Ubuntu
- 既存の Ubuntu の L4T ブートエントリ

## ビルド

最初に submodule を取得してください。

```sh
git submodule update --init --recursive
```

TF-A 用の AArch64 クロスツールチェーンと hekate 用の arm-none-eabi ツールチェーンが必要です。

```sh
nix develop
```

### Trusty

Linux x86_64、Android `repo`、Python 3.11 以降に加えて、ソースツリーを置く約 52 GiB の空き容量が要ります。

```sh
./trusty/sync.sh
./build/build-all.sh
```

### OP-TEE

Python 3 と `cryptography`、`pyelftools` モジュールを使います。Linux 側で必要な設定は [optee/](optee/) に書いてあります。

```sh
./build/build-all.sh -t optee
```

### 導入の前に

SD カードへの導入は[導入手順](docs/installing.ja.md)を参照してください。

## ライセンス

このプロジェクトで書いたコードは MIT ライセンスです。各コンポーネントのパッチには、それぞれの上流のライセンスが適用されます。 [NOTICE.ja.md](NOTICE.ja.md) を確認してください。
