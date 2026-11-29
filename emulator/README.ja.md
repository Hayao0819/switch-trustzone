# エミュレータ

[English](README.md)

Tegra X1 対応の QEMU である [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu) を用いたエミュレーターを起動します。QEMU 11.1.3の変更に追従し、動作に際したバグを修正するパッチもホストしています。

## すぐに試す

```sh
./build/start_emulator_optee.sh
./build/start_emulator_trusty.sh
```

`nix develop` の外で実行した場合は、スクリプトが自分で `nix develop` に入り直します。初回は QEMU、トラステッド OS を組み込んだ BL31、このリポジトリの hekate をビルドし、ファームウェアのログは UART-A に出るようにします。続いて `emulator/fetch.sh` が hekate 6.5.5 と switchroot Ubuntu Noble 5.1.2 (約 2 GiB) をダウンロードし、ハッシュを確かめます。OP-TEE の場合は OP-TEE ドライバ入りの L4T カーネルもビルドするので、初回はしばらくかかります。そのあと SD カードイメージを作って起動すると、パネルの表示がウィンドウに出て、シリアルコンソールは端末に残ります。2 回目以降はできあがっているものを使い回し、`-r` を付けたときだけファームウェアとイメージを作り直します。出力先は `build/out/emulator-optee` と `build/out/emulator-trusty` で、実機向けのビルドとは混ざりません。Trusty 版を使うには、`trusty/sync.sh` で Trusty のツリー (約 52 GiB) を取得しておく必要があります。

`-s` は BL31 とトラステッド OS をスタブから起動するだけにとどめます。`-c` はウィンドウを出さずに端末だけで動かし、`-G` は nvgpu ありで起動し、`-m PORT` は QEMU モニタを `127.0.0.1:PORT` に開きます。

パネルは Switch と同じく縦長なので、hekate と起動スプラッシュは横倒しに見えます。OP-TEE ではカーネルログに `optee: initialized driver` が出ます。起動は初回設定まで進み、Xorg が Ubuntu のデスクトップをパネルに描画します。キーボード、マウス、タッチの入力はまだありません。

## スタブから起動する

`./build/start_emulator_optee.sh -s` が実行するのは次の手順です。

```sh
./emulator/build.sh
./tf-a/build.sh -u -t optee
./optee/build.sh -u
./build/mkimage.sh -t optee
./emulator/run.sh -t optee
./emulator/run.sh -M tegrax1plus -t optee
```

`-u` を付けると TF-A と OP-TEE のログが UART-A に出るので、`run.sh` がそれを表示します。hekate と BPMP ファームウェアの役は `emulator/boot.S` が務めます。hekate と同じように BL31 のパラメータを PMC のセキュアスクラッチに書き込み、EL3 のまま BL31 へ飛びます。BL33 は `0xAA000000` に置いた `emulator/smcprobe.S` です。fast SMC でトラステッド OS の UID、リビジョン、機能、共有メモリを問い合わせ、yielding call を 1 回発行して、返ってきた値を UART-A に出力します。

どちらのマシンでも、TF-A v2.6 と v2.16 のどちらでも OP-TEE が起動し、非セキュアの EL2 で BL33 に到達することを確認しました。プローブには OP-TEE の UID、OS リビジョン 4.11、`0xF0000000` からの 2 MiB の共有メモリが返ってきます。yielding call では存在しないセッションを閉じようとするので、OP-TEE は TEE 由来の `TEE_ERROR_ITEM_NOT_FOUND` (`0xffff0008`) を返します。

## hekate 経由で L4T Ubuntu を起動する

`tegrax1plus` では実機と同じ起動の流れを動かせます。BPMP 上の hekate から BPMP ファームウェア、TF-A、U-Boot、Linux へと進み、SD カードイメージ上の switchroot Ubuntu 24.04 が起動します。起動スクリプトを使わずに手で進める場合は次のとおりです。

```sh
./emulator/fetch.sh
./emulator/build.sh
./emulator/mksd.sh -g
./emulator/run.sh -d build/out/sd.img -D gtk
```

`mksd.sh` は hekate と switchroot の起動ファイルを入れた FAT32 パーティションと、ルートファイルシステムを書き込みます。L4T のエントリで UART-A へのログ出力を有効にし、`emulator/overlays/emu.dts` を適用します。この overlay は、モデルがまだ揃っていない PCIe コントローラ、IMU、HDA を無効にするものです。`-g` を付けると GPU なしで起動します。GM20B のモデルでは nvgpu の電源投入までは通りますが、描画コマンドは実行しません。そのため `-g` では nvgpu を読み込まないようにし、Xorg を fbdev に切り替えます。`-t optee` を付けると、ステージングしたカードに対して `build/install-sd.sh` も実行します。リリース版の hekate がこのリポジトリの `hekate-8m.bin` をチェーンロードし、それが `bl31-optee.bin` と `optee.dtbo` でエントリを起動する形になります。`-l` は `optee/linux/build.sh` でビルドしたカーネルとモジュールに差し替えます。

```sh
./optee/build.sh -u
./tf-a/build.sh -u -t optee
./build/mkimage.sh -t optee
./hekate/build.sh
./optee/linux/build.sh
./emulator/mksd.sh -t optee -l -g -o build/out/sd-optee.img
./emulator/run.sh -d build/out/sd-optee.img -D gtk
```

`run.sh -d` は、hekate が Mariko 実機で確認するヒューズ値 (SKU ODIN、Iowa、DRAM ID 8) と、hekate を起動するローダーが PMC のセキュアスクラッチに残す "T214"/"MDC0" の印を与えます。

## 制限

メモリコントローラのモデルは SMMU による DMA の変換を行いますが、TZDRAM カーブアウトへのアクセスは拒否しません。そのため隔離の確認は引き続き実機で行う必要があります。SC7 はモデル化していません。GPU のモデルは PMU と FECS の falcon のファームウェアを動かさず、その応答だけを返します。GPU のヒューズが 0 として読めるので、nvgpu は非セキュアの起動経路を通ります。製品版の Switch では ACR 経由で falcon を起動するので、この点は実機と異なります。nvgpu はエラーなしで電源投入まで進みますが、GPU が描画コマンドを実行しないため、NVIDIA ドライバの Xorg は何も描画しません。
