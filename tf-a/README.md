# Trusted Firmware-A

[日本語](README.ja.md)

The default target is CTCaer's Tegra210 fork at `ed2ef6be`, which has been tested on hardware. The TF-A v2.16 target restores Tegra210, which upstream removed in v2.15, by rewinding `plat/nvidia/tegra` to the fork's v2.6 base. It builds but has not been tested on hardware.

## Build

```sh
./tf-a/build.sh
```

Build TF-A v2.16 with `./tf-a/build.sh -b upstream`. Pick the dispatcher with `-t trusty` or `-t optee`.
