# 構成

[English](architecture.md)

## ブート経路

```text
USB ペイロード -> stock hekate -> hekate-8m.bin
  -> BL31 (TF-A, EL3)
  -> BL32 (Trusty または OP-TEE, S-EL1)
  -> BL33 (U-Boot, EL2) -> Linux -> Ubuntu
```

stock hekate から、パッチされた `hekate-8m.bin` をチェインロードします。

`hekate-8m.bin` は TZDRAM を 8 MiB 予約し、`bl31.bin` を `TZDRAM_BASE` に、U-Boot を `0xAA000000` に置きます。`bl31.bin` の先頭 256 KiB が BL31 で、`BL32_BASE` から Trusted OS が続きます。

## メモリマップ

```text
0x080000000  +----------------------------+
             | Linux                      |
0x0FF5FFFFF  +----------------------------+
             | carveouts, GPU WPR, SECFW  |
0x0FF800000  +----------------------------+  TZDRAM_BASE
             | BL31                       |  256 KiB 領域
0x0FF840000  +----------------------------+  BL32_BASE
             | Trusty or OP-TEE           |
0x100000000  +----------------------------+  TZDRAM_END
             | Linux 第 2 バンク            |
0x17FFFFFFF  +----------------------------+
```

hekate が TZDRAM のベースアドレスとサイズを TF-A に渡し、TF-A がそれを Tegra のメモリコントローラに書き込みます。このカーブアウトレジスタの値で、U-Boot が使える DRAM が決まります。

TZDRAM は NVDEC/TSEC のカーブアウトとは別に設定します。SC7 サスペンドに使う SECFW カーブアウトはそのまま残します。

## インターフェース

| サービス | 結果 |
| -- | -- |
| `TRUSTED_OS_UID` | `f025ee40 4c30bca2 73a14c8c f18a7dc5` |
| SMCCC | 1.2 |
| PSCI | 1.1 |
| `AFFINITY_INFO` | CPU 0–3 が `ON` |

確認方法は [demo/](../demo/) を参照してください。

## hekate

`hekate-8m.bin` は専用のペイロードとメニュー (`hekate_ipl-tz.ini`、`ini-tz/`、`nyx-tz.bin`) を使います。既存のエントリは TZDRAM を 1 MiB 前提にしていますが、専用メニューがあるので同じ SD カードに共存できます。

## OP-TEE

OP-TEE は BL31 の後ろに残った TZDRAM、`0xFF840000` からの 7.75 MiB を使います。先頭 2 MiB がコアで、残りがトラステッドアプリケーションの領域です。

4.9 カーネルの OP-TEE ドライバは、予約済みの共有メモリがないと probe しません。既定では `0xF0000000` からの 2 MiB を使い、`optee.dtbo` がこれを Linux から外します。

`optee/linux` のカーネルは、switchroot のビルドスクリプトがクローンするのと同じツリーです (theofficialgman の `linux-dev` ブランチと switchroot の nvgpu `linux-3.4.0-r32.5`)。4.9 のツリーには Linaro がバックポートした TEE サブシステムと OP-TEE ドライバが入っているので、パッチは `tegra_linux_defconfig` で `CONFIG_TEE` と `CONFIG_OPTEE` を有効にするだけです。switchroot が使っていた Linaro GCC 7.5 はもう配布されていないため、ビルドには nixpkgs のクロス gcc を使い、gcc 7 になかった警告はエラーにしません。

## パッチ

各コンポーネントのパッチは `patches/` の下に、内容ごとのサブディレクトリに分けて名前順に当てます。OP-TEE と L4T カーネルはシリーズが 1 つなので `patches/` 直下に置いています。名前が `-fork` か `-upstream` で終わるサブディレクトリは、その名前の TF-A ベースでのみ使います。

既定の TF-A ベースは CTCaer の Tegra210 フォーク (`ed2ef6be`) です。TF-A v2.16 は、上流が v2.15 で削除した Tegra210 を `tf-a/patches/00-rewind-upstream` で戻し、そこへフォークのコミットを積み直したものです。flake のソースは submodule と同じリビジョンに固定しています。

## エミュレータ

`emulator/upstream` は QEMU 11.1.3 です。`emulator/fork` は [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu) です。`emulator/assemble.sh` がフォークを上流にマージし、`emulator/patches` がその結果を QEMU 11 に追従させ、各モデルを修正します。

`run.sh -d` は、hekate が Mariko 実機で確認するヒューズ値 (SKU ODIN、Iowa、DRAM ID 8) と、hekate を起動するローダーが PMC のセキュアスクラッチに残す "T214"/"MDC0" の印をマシンに与えます。

メモリコントローラのモデルは SMMU で DMA を変換しますが、TZDRAM カーブアウトへのアクセスは拒否しません。

GPU のモデルは PMU と FECS の falcon のファームウェアを動かさず、応答だけを返します。GPU のヒューズが 0 と読めるので nvgpu は非セキュアの起動経路を通りますが、製品版の Switch では ACR 経由で falcon を起動します。

GPU は描画コマンドを実行しないため、`mksd.sh -g` では nvgpu を読み込まず、Xorg を fbdev と llvmpipe で動かします。switchroot の libX11 は `XInitThreads` を自動で呼ばないので、`emulator/xinitthreads.c` を全プロセスに事前ロードします。
