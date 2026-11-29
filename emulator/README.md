# Emulator

[日本語](README.ja.md)

`emulator/upstream` pins QEMU 11.1.3 and `emulator/fork` pins [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu), a QEMU 9.2 fork with `tegrax1` (Erista) and `tegrax1plus` (Mariko) machines. `emulator/assemble.sh` merges the fork into upstream, keeping upstream wherever they conflict, and `emulator/patches` redoes those hunks for QEMU 11, then fixes the SD, GIC and Tegra X1 models in separate series. The machines have four Cortex-A57 cores with EL3, a GICv2 with security extensions at the Tegra X1 addresses, and models of the PMC, flow controller, memory controller and UARTs.

## Quick start

```sh
./build/start_emulator_optee.sh
./build/start_emulator_trusty.sh
```

Outside `nix develop`, the scripts rerun themselves inside it. The first run builds QEMU, BL31 with the trusted OS and this repository's hekate, with the firmware logging to UART-A. `emulator/fetch.sh` downloads hekate 6.5.5 and switchroot Ubuntu Noble 5.1.2 (about 2 GiB) and checks their hashes. For OP-TEE the script also builds the L4T kernel with the OP-TEE driver, which takes a while the first time. It then makes the SD card image and boots it: a window shows the panel and the serial console stays in the terminal. Later runs reuse what exists, and `-r` rebuilds the firmware and the image. The outputs go to `build/out/emulator-optee` and `build/out/emulator-trusty`, apart from the hardware builds. The Trusty script needs the Trusty tree from `trusty/sync.sh` (about 52 GiB).

`-s` only starts BL31 and the trusted OS from a stub, `-c` keeps everything on the terminal without a window, `-G` boots with nvgpu, and `-m PORT` opens the QEMU monitor on `127.0.0.1:PORT`.

The panel is portrait, as on the Switch, so hekate and the boot splash appear on their side. With OP-TEE the kernel log shows `optee: initialized driver`. The boot reaches the first-boot setup, and Xorg draws the Ubuntu desktop on the panel. There is no keyboard, mouse or touch input yet.

## Boot from a stub

`./build/start_emulator_optee.sh -s` runs these steps:

```sh
./emulator/build.sh
./tf-a/build.sh -u -t optee
./optee/build.sh -u
./build/mkimage.sh -t optee
./emulator/run.sh -t optee
./emulator/run.sh -M tegrax1plus -t optee
```

`-u` sends the TF-A and OP-TEE logs to UART-A, which `run.sh` prints. `emulator/boot.S` takes the place of hekate and the BPMP firmware: it writes the BL31 parameters to PMC secure scratch the way hekate does and jumps to BL31 at EL3. BL33 is `emulator/smcprobe.S` at `0xAA000000`: it asks the trusted OS for its UID, revision, capabilities and shared memory with fast SMCs, makes one yielding call, and prints the replies on UART-A.

With TF-A v2.6 or v2.16, both machines start OP-TEE and reach BL33 at non-secure EL2. The probe reads back the OP-TEE UID, OS revision 4.11, and 2 MiB of shared memory at `0xF0000000`. The yielding call closes a session that does not exist, and OP-TEE answers it with `TEE_ERROR_ITEM_NOT_FOUND` (`0xffff0008`) from the TEE.

## Boot L4T Ubuntu through hekate

`tegrax1plus` runs the real boot chain: hekate on the BPMP, the BPMP firmware, TF-A, U-Boot, Linux and switchroot Ubuntu 24.04 from an SD card image. Without the start scripts, the steps are:

```sh
./emulator/fetch.sh
./emulator/build.sh
./emulator/mksd.sh -g
./emulator/run.sh -d build/out/sd.img -D gtk
```

`mksd.sh` writes a FAT32 partition with hekate and the switchroot boot files, then the root file system. It turns on UART-A logging in the L4T entry and adds `emulator/overlays/emu.dts`, which disables the PCIe controller, the IMU and HDA until their models are complete. `-g` boots without the GPU: the GM20B model lets nvgpu power on but does not execute rendering commands, so `-g` keeps nvgpu from loading and switches Xorg to fbdev. `-t optee` also runs `build/install-sd.sh` on the staged card, so the release hekate chainloads this repository's `hekate-8m.bin`, which boots the entry with `bl31-optee.bin` and `optee.dtbo`. `-l` puts in the kernel and modules from `optee/linux/build.sh`:

```sh
./optee/build.sh -u
./tf-a/build.sh -u -t optee
./build/mkimage.sh -t optee
./hekate/build.sh
./optee/linux/build.sh
./emulator/mksd.sh -t optee -l -g -o build/out/sd-optee.img
./emulator/run.sh -d build/out/sd-optee.img -D gtk
```

`run.sh -d` gives the machine the fuse values hekate checks on a Mariko unit (SKU ODIN, Iowa, DRAM ID 8) and the "T214"/"MDC0" markers that the loader starting hekate leaves in PMC secure scratch.

## Limits

The memory controller model translates DMA through the SMMU but does not block access to the TZDRAM carveout, so isolation still has to be checked on hardware. SC7 is not modelled. The GPU model answers for the PMU and FECS falcons instead of running their firmware, and nvgpu takes the non-secure boot path because the GPU fuses read 0, whereas a retail Switch boots the falcons through ACR. nvgpu powers on without errors, but the GPU does not execute rendering commands, so Xorg with the NVIDIA driver never draws.
