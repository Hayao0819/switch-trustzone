# Architecture

[日本語](architecture.ja.md)

## Boot chain

```text
USB payload -> first-stage hekate -> hekate-8m.bin
  -> BL31 (TF-A, EL3)
  -> BL32 (Trusty or OP-TEE, S-EL1)
  -> BL33 (U-Boot, EL2) -> Linux -> Ubuntu
```

The first stage is the stock hekate. It chainloads `hekate-8m.bin`, the second stage built in this repository.

`hekate-8m.bin` reserves 8 MiB of TZDRAM. It places `bl31.bin` at `TZDRAM_BASE` and U-Boot at `0xAA000000`. The first 256 KiB of `bl31.bin` is BL31; the trusted OS starts at `BL32_BASE`.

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

hekate passes the TZDRAM base address and size to TF-A, which writes them to the Tegra memory controller. The carveout registers determine the DRAM U-Boot can use.

TZDRAM is configured separately from the NVDEC/TSEC carveouts. The SECFW carveout stays available for SC7 suspend.

## Verified interface

| Service | Result |
| -- | -- |
| `TRUSTED_OS_UID` | `f025ee40 4c30bca2 73a14c8c f18a7dc5` |
| SMCCC | 1.2 |
| PSCI | 1.1 |
| `AFFINITY_INFO` | CPU 0–3 `ON` |

The checks are in [demo/](../demo/).

## hekate

`hekate-8m.bin` uses its own payload and menu (`hekate_ipl-tz.ini`, `ini-tz/`, `nyx-tz.bin`). Existing entries assume 1 MiB of TZDRAM; the separate menu lets both live on the same SD card.

## OP-TEE

OP-TEE gets the TZDRAM left after BL31: 7.75 MiB from `0xFF840000`. The first 2 MiB hold the core; the rest holds trusted applications.

The OP-TEE driver in the 4.9 kernel probes only when reserved shared memory exists. The default is 2 MiB at `0xF0000000`, taken out of Linux by `optee.dtbo`.

`optee/linux` holds the kernel trees switchroot's build script clones: theofficialgman's `linux-dev` branches and switchroot's nvgpu `linux-3.4.0-r32.5`. Linaro backported the TEE subsystem and the OP-TEE driver into the 4.9 tree, so the only patch needed enables `CONFIG_TEE` and `CONFIG_OPTEE` in `tegra_linux_defconfig`. switchroot's Linaro GCC 7.5 is no longer distributed, so the build uses the nixpkgs cross gcc and does not treat the warnings gcc 7 lacked as errors.

## Patches

Each component keeps its patches under `patches/`, one subdirectory per topic, applied in name order. OP-TEE and the L4T kernel have a single series and keep it directly in `patches/`. Subdirectories ending in `-fork` or `-upstream` apply only to the TF-A base of that name.

The default TF-A base is CTCaer's Tegra210 fork at `ed2ef6be`. TF-A v2.16 restores Tegra210, which upstream removed in v2.15: `tf-a/patches/00-rewind-upstream` rewinds the tree, and the fork's commits are replayed on top. The flake pins the same revisions as the submodules.

## Emulator

`emulator/upstream` is QEMU 11.1.3. `emulator/fork` is [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu). `emulator/assemble.sh` merges the fork into upstream, and `emulator/patches` ports the result to QEMU 11 and fixes the models.

`run.sh -d` gives the machine the fuse values hekate checks on a Mariko unit (SKU ODIN, Iowa, DRAM ID 8), plus the "T214"/"MDC0" markers the loader starting hekate leaves in PMC secure scratch.

The memory controller model translates DMA through the SMMU but does not block access to the TZDRAM carveout.

The GPU model answers for the PMU and FECS falcons instead of running their firmware. Its GPU fuses read 0, so nvgpu takes the non-secure boot path; a retail Switch boots the falcons through ACR.

The GPU executes no rendering commands, so `mksd.sh -g` keeps nvgpu unloaded and runs Xorg on fbdev with llvmpipe. switchroot's libX11 does not call `XInitThreads` by itself, so `emulator/xinitthreads.c` is preloaded into every process.
