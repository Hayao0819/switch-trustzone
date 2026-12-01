# OP-TEE

[English](README.md)

[OP-TEE OS](https://github.com/OP-TEE/optee_os) 4.11.0 を BL32 としてビルドします。

## ビルド

```sh
./build/build-all.sh -t optee
```

`build/out` に `tee-raw.bin`、`bl31-optee.bin`、`optee.dtbo` ができます。共有メモリの場所は `-s` と `-z` で変えられます。

## Linux

OP-TEE ドライバを有効にした L4T カーネルをビルドします。

```sh
git submodule update --init optee/linux/kernel-4.9 optee/linux/nvidia optee/linux/nvgpu
./optee/linux/build.sh
```

SD カードの起動パーティションと Ubuntu のルートファイルシステムをマウントして導入します。

```sh
sudo ./build/install-sd.sh -t optee -k <ルートのマウントポイント> <SD のマウントポイント>
```

起動後、カーネルログに `optee: initialized driver` が出れば成功です。`tee-supplicant` は Ubuntu の `optee-client` パッケージで入ります。
