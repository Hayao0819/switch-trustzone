# Emulator

[日本語](README.ja.md)

`emulator/upstream` pins QEMU 11.1.3 and `emulator/fork` pins [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu), a QEMU 9.2 fork with `tegrax1` (Erista) and `tegrax1plus` (Mariko) machines. `emulator/assemble.sh` merges the fork into upstream, keeping upstream wherever they conflict, and `emulator/patches` redoes those hunks for QEMU 11, then fixes the SD, GIC and Tegra X1 models in separate series. The machines have four Cortex-A57 cores with EL3, a GICv2 with security extensions at the Tegra X1 addresses, and models of the PMC, flow controller, memory controller and UARTs.

## Boot from a stub

To boot from a stub:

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
