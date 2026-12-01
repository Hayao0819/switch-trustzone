# エミュレータ

[English](README.md)

Tegra X1 対応の QEMU である [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu) を用いたエミュレーターを起動します。

## すぐに試す

実行には `nix` が必要です。

```sh
# OP-TEEをQEMUで起動
# カーネルコンパイルを伴うので遅いです。
./build/start_emulator_optee.sh

# TrustyをQEMUで起動
# 事前にソースを取得しておいてください
./build/start_emulator_trusty.sh
```

詳細な使い方は `-h` で確認してください。

## 使い方

マウスでタッチパネルを操作できます。

Page Up、Page Down、Home キーが音量上げ、音量下げ、HOME ボタンになります。

hekate は Ubuntu を起動する前にロゴを 3 秒出し、その間 Page Down を押し続けるとメニューに入ります。

エミュレータ用イメージでは`switch` (パスワードも `switch`) が作成され、自動ログインします。

## スクリプトを使わずに起動する

### 最小限の Stub

`./build/start_emulator_optee.sh -s` は以下を実行します。

```sh
./emulator/build.sh
./tf-a/build.sh -u -t optee
./optee/build.sh -u
./build/mkimage.sh -t optee
./emulator/run.sh -t optee
./emulator/run.sh -M tegrax1plus -t optee
```

[`boot.S`](./boot.S) で起動します。その後、 [`smcprobe.S`](./smcprobe.S)が実行されます。

### hekate 経由で L4T Ubuntu を起動する

switchroot の Ubuntu をそのまま起動します。

```sh
./emulator/fetch.sh
./emulator/build.sh
./emulator/mksd.sh -g -u switch
./emulator/run.sh -d build/out/sd.img -D gtk
```

OP-TEE を組み込んだ Ubuntu を起動します。

```sh
./optee/build.sh -u
./tf-a/build.sh -u -t optee
./build/mkimage.sh -t optee
./hekate/build.sh
./optee/linux/build.sh
./emulator/mksd.sh -t optee -l -g -u switch -o build/out/sd-optee.img
./emulator/run.sh -d build/out/sd-optee.img -D gtk
```

## 制限

### MMU

TZDRAM の隔離はモデル化していません。隔離は実機で確認してください。

### GPU

GPU は描画しません。デスクトップは CPU で描画するため、表示まで数分かかります。
