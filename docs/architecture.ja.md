# 構成

[English](architecture.md)

## ブート経路

```text
USB ペイロード -> 第一段の hekate -> hekate-8m.bin
  -> BL31 (TF-A, EL3)
  -> BL32 (Trusty または OP-TEE, S-EL1)
  -> BL33 (U-Boot, EL2) -> Linux -> Ubuntu
```

第二段の hekate は TZDRAM を 8 MiB 予約し、`bl31.bin` を `TZDRAM_BASE` に、U-Boot を `0xAA000000` に置きます。

`bl31.bin` の先頭 256 KiB が BL31 で、`BL32_BASE` から後ろに Trusted OS が続く構成です。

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

hekate が TZDRAM のベースアドレスとサイズを TF-A に渡し、TF-A がそれを Tegra のメモリコントローラに書き込みます。U-Boot が使える DRAM の範囲は、このカーブアウトレジスタの値で決まります。

TZDRAM は NVDEC/TSEC のカーブアウトとは別枠です。SC7 サスペンドに使う SECFW カーブアウトもそのまま残ります。

## インターフェース

| サービス | 結果 |
| -- | -- |
| `TRUSTED_OS_UID` | `f025ee40 4c30bca2 73a14c8c f18a7dc5` |
| SMCCC | 1.2 |
| PSCI | 1.1 |
| `AFFINITY_INFO` | CPU 0–3 が `ON` |

確認方法は [demo/](../demo/) を参照してください。
