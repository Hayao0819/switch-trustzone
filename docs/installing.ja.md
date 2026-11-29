# SD への導入

[English](installing.md)

作業の前に、SD カードをバックアップしておいてください。

SD カードは PC に直接マウントしても、hekate の USB マスストレージ (UMS) でつないでもかまいません。

## 導入

ビルドが済んだら、次のコマンドを実行します。

```sh
./build/install-sd.sh [-t trusty|optee] [-e エントリ名] [-f テンプレート名] [-i ルートのラベル] <マウントポイント>
```

エントリ名 (`-e`) を省略すると `ubuntu-jammy-repo` になります。新しいエントリは既存のエントリを複製して作り、`-f` がなければ `switchroot/` の下で `uImage` を持つ最初のエントリを複製元に選びます。新しいエントリの ini には複製元のエントリと同じルートパーティションのラベル (Ubuntu 24.04 なら `SWR-NOB`) が入り、`-i` で変えられます。

既存のファイルは、初めて置き換えるときに限り `<名前>.bak` へ退避されます。シンボリックリンクを見つけた時点で処理は止まり、書き込んだファイルは `O_DIRECT` で読み直して照合しています。途中で失敗したら、それまでに書き込んだパスの一覧が出ます。

あとは第一段の hekate のメニューで **Payloads → hekate-8m.bin** を選べば、Ubuntu が自動で起動します。第二段のメニューを開きたいときは、`bootwait` の待ち時間のうちに VOL- を押してください。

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

`switchroot/<エントリ>/bl31.bin` と `bootloader/payloads/hekate-8m.bin` は、`.bak` から戻せば元どおりです。インストーラーがエントリを新しく作った場合は、復元ではなくエントリのディレクトリごと削除します。導入前になかった `bootloader/ini-tz/L4T-<エントリ>.ini` と `bootloader/hekate_ipl-tz.ini` も消してから、第一段のペイロードでコールドブートしてください。

`reboot-to-payload` で起動するのは、eMMC に保存されている hekate です。第一段で別のペイロードを使うなら、本体の電源を完全に切ってから USB で注入します。
