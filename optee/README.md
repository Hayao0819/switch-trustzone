# OP-TEE

[日本語](README.ja.md)

Builds [OP-TEE OS](https://github.com/OP-TEE/optee_os) 4.11.0 as BL32. It has not run on hardware yet.

## Build

```sh
./build/build-all.sh -t optee
```

This writes `tee-raw.bin`, `bl31-optee.bin` and `optee.dtbo` to `build/out`. Move the shared memory with `-s` and `-z`.

## Linux

Build the L4T kernel with the OP-TEE driver enabled:

```sh
git submodule update --init optee/linux/kernel-4.9 optee/linux/nvidia optee/linux/nvgpu
./optee/linux/build.sh
```

Mount the SD card's boot partition and the Ubuntu root file system, then install it. The modules also apply to every other entry that uses the same root file system.

```sh
sudo ./build/install-sd.sh -t optee -k <root-mount-point> <sd-mount-point>
```

After boot, the kernel log shows `optee: initialized driver`. `tee-supplicant` comes with Ubuntu's `optee-client` package.
