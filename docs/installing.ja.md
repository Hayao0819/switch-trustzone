# SD への導入

[English](installing.md)

作業の前に、SD カードをバックアップしておいてください。

SD カードは PC に直接マウントしても、hekate の USB マスストレージ (UMS) でつないでもかまいません。

## 導入

`install-sd.sh`は既存の Ubuntu のエントリを複製して TrustZone 対応化を行います。

```sh
./build/install-sd.sh [-t trusty|optee] [-e エントリ名] [-f テンプレート名] [-i ルートのラベル] [-k ルートのマウントポイント] <マウントポイント>
```

## 確認

```sh
nproc
sudo insmod demo/smcprobe.ko
sudo dmesg | grep TRUSTED_OS_UID
sudo rtcwake -m mem -s 20
sudo demo/tz-isolation-demo.sh
```

`nproc` が 4 を返し、Trusted OS の UUID が `f025ee40 4c30bca2 73a14c8c f18a7dc5` (Trusty) で、SC7 から復帰できれば、起動に成功しています。最後のコマンドでは、TZDRAM の境界として `0xFF800000` が表示されます。

## 復旧

`install-sd.sh` が置き換えたファイルを元に戻し、追加したファイルを削除します。

```sh
./build/uninstall-sd.sh <マウントポイント>
```

OP-TEE のカーネルも導入したときは、`-k <ルートのマウントポイント>` も付けてください。

実行後、完全に Switch を再起動してください。
