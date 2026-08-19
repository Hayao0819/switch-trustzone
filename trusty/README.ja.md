# Trusty

[English](README.md)

BL32 は AOSP の `generic-arm64` プロジェクトからビルドします。

## ビルド

```sh
./trusty/sync.sh
./trusty/build.sh
```

Android `repo` で同期したソースツリーは約 52 GiB を占めます。ビルド環境は Linux x86_64、Python 3.11 以降です。

既定では固定リビジョンを同期します。上流の最新ブランチを試す場合は `--tip` を付けてください。
