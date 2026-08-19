# switch-trustzone

[English](README.md)

Erista Tegra X1 を搭載した Nintendo Switch の switchroot L4T Ubuntu で、Trusted Firmware-A を EL3、[Google Trusty](https://source.android.com/docs/security/features/trusty) を BL32 として起動します。

## 実機での確認

動作確認は、RCM の脆弱性が残る未対策の Erista 実機に switchroot L4T Ubuntu 22.04 (カーネル 4.9.140-l4t) を入れた環境でのみ行っています。

- 4 コアすべてが起動する
- Trusty が `TRUSTED_OS_UID` に応答する
- SC7 へサスペンドし、元の状態へ復帰する
- Linux から TZDRAM を読むと、メモリコントローラがアクセスを拒否する

対策済みの Erista と Mariko では試していません。

確認に使ったプログラムと実行例は [demo/](demo/) にあります。

ブート経路とメモリマップは [構成](docs/architecture.ja.md) にあります。

## 前提

- hekate のペイロードを起動できる Nintendo Switch (Erista Tegra X1)
- SD カードに導入済みの hekate と switchroot L4T Ubuntu
- 既存の L4T ブートエントリ。インストーラがこれを複製して新しいエントリを作ります

## ビルド

- Trusty 用の Linux x86_64、Android `repo`、Python 3.11 以降
- TF-A 用の AArch64 クロスツールチェーン
- hekate 用の devkitARM
- Trusty のソースツリーを置く約 52 GiB の空き容量

```sh
git submodule update --init --recursive
./trusty/sync.sh
./build/build-all.sh
```

`nix develop` で devkitARM 以外のツールが揃います。Nix を使った TF-A のビルド方法は [build/](build/) にあります。

SD カードへコピーする前に [導入手順](docs/installing.ja.md)を確認してください。このビルドは 8 MiB の TZDRAM を予約するため、1 MiB を前提とする既存のブートエントリとは hekate のペイロードとメニューを分けています。

## ライセンス

このプロジェクトで書いたコードは MIT ライセンスです。各コンポーネントのパッチには、それぞれの上流ライセンスが適用されます。内訳は [NOTICE.ja.md](NOTICE.ja.md) に記載しています。
