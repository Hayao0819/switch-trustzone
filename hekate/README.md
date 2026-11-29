# hekate

[日本語](README.ja.md)

The build is based on [CTCaer/hekate](https://github.com/CTCaer/hekate) v6.5.5. The second-stage hekate uses 8 MiB of TZDRAM and a separate menu, allowing existing 1 MiB entries to remain on the same SD card. It retains the SECFW carveout required for SC7 suspend.

## Build

```sh
./hekate/build.sh
```

The patches make the makefiles call `arm-none-eabi-gcc`, `objcopy` and `strip` from `PATH`, which `nix develop` provides through the Arm GNU Toolchain. Pass `-c` to use a different prefix.

This toolchain's build has not been booted on hardware yet.
