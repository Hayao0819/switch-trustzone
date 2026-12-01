# Emulator

[日本語](README.ja.md)

Runs an emulator built on [yellows8/tegra_qemu](https://github.com/yellows8/tegra_qemu), a QEMU with Tegra X1 support.

## Quick start

Running it requires `nix`.

```sh
# Boot OP-TEE in QEMU
# Slow, because it compiles the kernel
./build/start_emulator_optee.sh

# Boot Trusty in QEMU
# Fetch the source first
./build/start_emulator_trusty.sh
```

See `-h` for details.

## Usage

The mouse drives the touch panel.

Page Up, Page Down and Home press volume up, volume down and the HOME button.

hekate shows its logo for 3 seconds before it boots Ubuntu. Hold Page Down during that time to open its menu.

The emulator image creates the user `switch` (password `switch`) and logs it in automatically.

## Boot without the scripts

### Minimal stub

`./build/start_emulator_optee.sh -s` runs these steps:

```sh
./emulator/build.sh
./tf-a/build.sh -u -t optee
./optee/build.sh -u
./build/mkimage.sh -t optee
./emulator/run.sh -t optee
./emulator/run.sh -M tegrax1plus -t optee
```

[`boot.S`](./boot.S) starts the machine, then [`smcprobe.S`](./smcprobe.S) runs.

### Boot L4T Ubuntu through hekate

Boot switchroot's Ubuntu as it is:

```sh
./emulator/fetch.sh
./emulator/build.sh
./emulator/mksd.sh -g -u switch
./emulator/run.sh -d build/out/sd.img -D gtk
```

Boot Ubuntu with OP-TEE:

```sh
./optee/build.sh -u
./tf-a/build.sh -u -t optee
./build/mkimage.sh -t optee
./hekate/build.sh
./optee/linux/build.sh
./emulator/mksd.sh -t optee -l -g -u switch -o build/out/sd-optee.img
./emulator/run.sh -d build/out/sd-optee.img -D gtk
```

## Limits

### MMU

TZDRAM isolation is not modelled. Check it on hardware.

### GPU

The GPU does not draw. The desktop is drawn on the CPU, so it takes a few minutes to appear.
