# Architecture

[日本語](architecture.ja.md)

## Boot chain

```text
USB payload -> first-stage hekate -> hekate-8m.bin
  -> BL31 (TF-A, EL3)
  -> BL32 (Trusty or OP-TEE, S-EL1)
  -> BL33 (U-Boot, EL2) -> Linux -> Ubuntu
```

The second-stage hekate reserves 8 MiB of TZDRAM, places `bl31.bin` at `TZDRAM_BASE`, and places U-Boot at `0xAA000000`.

The first 256 KiB of `bl31.bin` contains BL31; the trusted OS starts at `BL32_BASE`.

## Memory map

```text
0x080000000  +----------------------------+
             | Linux                      |
0x0FF5FFFFF  +----------------------------+
             | carveouts, GPU WPR, SECFW  |
0x0FF800000  +----------------------------+  TZDRAM_BASE
             | BL31                       |  256 KiB region
0x0FF840000  +----------------------------+  BL32_BASE
             | Trusty or OP-TEE           |
0x100000000  +----------------------------+  TZDRAM_END
             | Linux, second bank         |
0x17FFFFFFF  +----------------------------+
```

hekate passes the TZDRAM base address and size to TF-A, which writes them to the Tegra memory controller. The carveout registers determine the DRAM available to U-Boot.

TZDRAM is configured separately from the NVDEC/TSEC carveouts, leaving the SECFW carveout available for SC7 suspend.

## Verified interface

| Service | Result |
| -- | -- |
| `TRUSTED_OS_UID` | `f025ee40 4c30bca2 73a14c8c f18a7dc5` |
| SMCCC | 1.2 |
| PSCI | 1.1 |
| `AFFINITY_INFO` | CPU 0–3 `ON` |

See [demo/](../demo/) for the checks.
