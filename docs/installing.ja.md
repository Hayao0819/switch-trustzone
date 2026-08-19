# SD への導入

[English](installing.md)

作業前に SD カードをバックアップしてください。

SD カードは直接マウントするか、hekate の USB マスストレージ (UMS) で接続します。

## 導入

ビルド後、次のコマンドを実行してください。

```sh
./build/install-sd.sh <マウントポイント> [エントリ名] [テンプレート名]
```

エントリ名のデフォルトは `ubuntu-jammy-repo` です。新規エントリは既存のエントリから複製します。テンプレート名を省略すると、`switchroot/` 以下で `uImage` を持つ最初のエントリを選びます。

既存ファイルは、最初に置き換えるときだけ `<名前>.bak` へ退避します。シンボリックリンクを検出すると停止し、書き込んだファイルは `O_DIRECT` で読み直して照合します。途中で失敗した場合は、それまでに書き込んだパスを表示します。

第一段の hekate のメニューで **Payloads → hekate-8m.bin** を選ぶと、Ubuntu が自動で起動します。第二段のメニューを開く場合は、`bootwait` の待ち時間中に VOL- を押してください。

## 確認

```sh
nproc
sudo insmod demo/smcprobe.ko
sudo dmesg | grep TRUSTED_OS_UID
sudo rtcwake -m mem -s 20
sudo demo/tz-isolation-demo.sh
```

`nproc` が 4、Trusty UUID が `f025ee40 4c30bca2 73a14c8c f18a7dc5` になり、SC7 から復帰できれば起動は成功です。最後のコマンドでは、TZDRAM の境界が `0xFF800000` と表示されます。

## 復旧

`switchroot/<エントリ>/bl31.bin` と `bootloader/payloads/hekate-8m.bin` は `.bak` から戻してください。インストーラーがエントリを作成した場合は、復元の代わりにそのエントリディレクトリを削除します。導入前にはなかった `bootloader/ini-tz/L4T-<エントリ>.ini` と `bootloader/hekate_ipl-tz.ini` も削除し、第一段のペイロードからコールドブートしてください。

`reboot-to-payload` で起動するのは、eMMC に保存された hekate です。別のペイロードを第一段で使う場合は、本体の電源を完全に切ってから USB で注入してください。
