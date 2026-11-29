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
