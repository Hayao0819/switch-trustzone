# OP-TEE

[日本語](README.ja.md)

Builds [OP-TEE OS](https://github.com/OP-TEE/optee_os) as BL32. `optee/upstream` pins the 4.11.0 release, and the patch in `optee/patches` adds a `tegra210` platform. It has not run on hardware yet.

## Build

```sh
./build/build-all.sh -t optee
```

This produces `tee-raw.bin`, `bl31-optee.bin`, and `optee.dtbo`. `optee.dtbo` adds the `/firmware/optee` node and reserves the shared memory from Linux.

## Memory

OP-TEE takes the TZDRAM left after BL31, 7.75 MiB from `0xFF840000`. The core is mapped in the first 2 MiB, and the remaining memory holds trusted applications.

The OP-TEE driver in the 4.9 kernel will not probe without a reserved shared memory region. The default is 2 MiB at `0xF0000000`. Pass `-s` and `-z` to `build-all.sh` or `optee/build.sh` to move it. Whether anything else on the device uses this region has not been checked.

## Linux

`optee/linux` builds the switchroot L4T kernel with the driver. `kernel-4.9`, `nvidia` and `nvgpu` are the trees switchroot's build script clones: theofficialgman's `linux-dev` branches and switchroot's nvgpu `linux-3.4.0-r32.5`. They sit side by side because the kernel Makefile looks for the other two at `../nvidia` and `../nvgpu`. The 4.9 tree already carries Linaro's backport of the TEE subsystem and the OP-TEE driver, so the one patch in `optee/linux/patches` only turns on `CONFIG_TEE` and `CONFIG_OPTEE` in `tegra_linux_defconfig`.

```sh
git submodule update --init optee/linux/kernel-4.9 optee/linux/nvidia optee/linux/nvgpu
./optee/linux/build.sh
```

The build writes `uImage` and `linux-modules.tar.gz` to `build/out`. Copy `uImage` into the switchroot entry directory, unpack the modules into `/lib` on the root file system, and add `optee` to the entry's `dtb_overlays` so that U-Boot applies `overlays/optee.dtbo`. switchroot builds its kernel with Linaro GCC 7.5, which Linaro no longer hosts. This build uses the nixpkgs cross gcc instead and turns the warnings that gcc 7 lacked back from errors into warnings. Once the driver probes, the kernel log shows `optee: initialized driver`. `tee-supplicant` is packaged in Ubuntu 24.04 (`optee-client` 4.1.0).
