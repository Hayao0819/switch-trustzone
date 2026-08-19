# switch-trustzone

[日本語](README.ja.md)

Runs [Google Trusty](https://source.android.com/docs/security/features/trusty) as BL32 with Trusted Firmware-A at EL3 on a Nintendo Switch with an Erista Tegra X1 and switchroot L4T Ubuntu.

## Hardware status

Verified only on an unpatched, RCM-exploitable Erista unit running switchroot L4T Ubuntu 22.04 with kernel 4.9.140-l4t, where:

- all four CPU cores start;
- Trusty responds to `TRUSTED_OS_UID`;
- an SC7 suspend/resume cycle completes;
- Linux reads of TZDRAM are rejected by the memory controller.

Patched Erista and Mariko units are untested.

See [demo/](demo/) for the on-device checks.

The boot chain and memory map are in the [architecture guide](docs/architecture.md).

## Requirements

- a Nintendo Switch (Erista Tegra X1) able to boot hekate payloads;
- hekate and switchroot L4T Ubuntu already installed on its SD card;
- an existing L4T boot entry, which the installer copies to create a new one.

## Build

- Linux x86_64, the Android `repo` launcher, and Python 3.11 or later for Trusty;
- an AArch64 cross toolchain for TF-A;
- devkitARM for hekate;
- about 52 GiB for the pinned Trusty source tree.

```sh
git submodule update --init --recursive
./trusty/sync.sh
./build/build-all.sh
```

`nix develop` provides the tools except devkitARM. [build/](build/) also documents how to build TF-A with Nix.

Read [docs/installing.md](docs/installing.md) before copying the artifacts to an SD card. This build reserves 8 MiB of TZDRAM, so it uses a separate hekate payload and menu from existing boot entries configured for 1 MiB.

## Licence

Project code is MIT licensed. Component patches retain the licence of their upstream project; see [NOTICE.md](NOTICE.md).
