# 構成

[English](architecture.md)

## ブート経路

```text
USB ペイロード -> 第一段の hekate -> hekate-8m.bin
  -> BL31 (TF-A, EL3)
  -> BL32 (Trusty, S-EL1)
  -> BL33 (U-Boot, EL2) -> Linux -> Ubuntu
```

第二段の hekate は 8 MiB の TZDRAM を予約し、`bl31.bin` を `TZDRAM_BASE`、U-Boot を `0xAA000000` へ配置します。

`bl31.bin` の先頭 256 KiB が BL31、`BL32_BASE` 以降が Trusty です。

## メモリマップ

```text
0x080000000  +----------------------------+
             | Linux                      |
0x0FF5FFFFF  +----------------------------+
             | carveouts, GPU WPR, SECFW  |
0x0FF800000  +----------------------------+  TZDRAM_BASE
             | BL31                       |  256 KiB 領域
0x0FF840000  +----------------------------+  BL32_BASE
             | Trusty                     |
0x100000000  +----------------------------+  TZDRAM_END
             | Linux 第 2 バンク          |
0x17FFFFFFF  +----------------------------+
```

hekate は TZDRAM のベースアドレスとサイズを TF-A へ渡し、TF-A が Tegra のメモリコントローラへ設定します。U-Boot が使える DRAM の範囲はカーブアウトレジスタから決まります。

TZDRAM は NVDEC/TSEC のカーブアウトとは別に設定し、SC7 サスペンドに使う SECFW カーブアウトは残します。

## 確認済みインターフェース

| サービス | 結果 |
| -- | -- |
| `TRUSTED_OS_UID` | `f025ee40 4c30bca2 73a14c8c f18a7dc5` |
| SMCCC | 1.2 |
| PSCI | 1.1 |
| `AFFINITY_INFO` | CPU 0–3 が `ON` |

確認方法は [demo/](../demo/) にあります。
