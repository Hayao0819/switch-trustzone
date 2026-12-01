# switch-trustzone

[日本語](README.ja.md)

Boots switchroot L4T Ubuntu on a Nintendo Switch with an Erista Tegra X1, with Trusted Firmware-A at EL3 and [Google Trusty](https://source.android.com/docs/security/features/trusty) or [OP-TEE OS](https://github.com/OP-TEE/optee_os) as BL32.

## Demo and documentation

The [demo](demo/) lets you check from Ubuntu that it works.

It has been tested on an unpatched Erista. [OP-TEE](optee/) support is currently highly experimental.

The [emulator](emulator/) checks that TF-A and OP-TEE boot on a QEMU model of the Tegra X1; `./build/start_emulator_optee.sh` builds what it needs and boots Ubuntu on it.

See the [architecture guide](docs/architecture.md) for details.

## Requirements

- a Nintendo Switch (Erista Tegra X1) able to boot hekate payloads;
- hekate and switchroot L4T Ubuntu already installed on its SD card;
- an existing L4T boot entry for Ubuntu.

## Build

Fetch the submodules first.

```sh
git submodule update --init --recursive
```

The build needs an AArch64 cross toolchain for TF-A and an arm-none-eabi toolchain for hekate.

```sh
nix develop
```

### Trusty

Trusty needs Linux x86_64, the Android `repo` launcher, Python 3.11 or later, and about 52 GiB of free space for its source tree.

```sh
./trusty/sync.sh
./build/build-all.sh
```

### OP-TEE

OP-TEE needs Python 3 with the `cryptography` and `pyelftools` modules. The Linux-side setup is described in [optee/](optee/).

```sh
./build/build-all.sh -t optee
```

### Before installing

See the [installation guide](docs/installing.md) to install to the SD card.

## Licence

The code written for this project is MIT licensed. Each component's patches carry the licence of its upstream project. See [NOTICE.md](NOTICE.md).
