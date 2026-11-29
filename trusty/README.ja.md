# Trusty

[English](README.md)

BL32 の Trusty は、AOSP の `generic-arm64` プロジェクトからビルドします。

## ビルド

```sh
./trusty/sync.sh
./trusty/build.sh
```

Android `repo` で同期したソースツリーは約 52 GiB を占めます。ビルドには Linux x86_64 と Python 3.11 以降が必要です。

既定では固定したリビジョンを同期します。上流の最新ブランチを試したいときは、`trusty/sync.sh` に `-l` を付けてください。
