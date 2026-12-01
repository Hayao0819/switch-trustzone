# SD installation

[日本語](installing.ja.md)

Back up the SD card before starting.

Mount the SD card directly or connect it through hekate's USB Mass Storage (UMS) mode.

## Install

`install-sd.sh` clones an existing Ubuntu entry and adds TrustZone support to the copy.

```sh
./build/install-sd.sh [-t trusty|optee] [-e entry-name] [-f template-entry] [-i root-label] [-k root-mount-point] <mount-point>
```

The stock hekate chainloads the hekate modified for this project.

## Verify

```sh
nproc
sudo insmod demo/smcprobe.ko
sudo dmesg | grep TRUSTED_OS_UID
sudo rtcwake -m mem -s 20
sudo demo/tz-isolation-demo.sh
```

The boot succeeded if `nproc` reports 4, the trusted OS UUID is `f025ee40 4c30bca2 73a14c8c f18a7dc5` (Trusty), and the system resumes from SC7. The last command displays the TZDRAM boundary at `0xFF800000`.

## Recovery

This puts back the files `install-sd.sh` replaced and removes the ones it added.

```sh
./build/uninstall-sd.sh <mount-point>
```

If you also installed the OP-TEE kernel, add `-k <root-mount-point>`.

Afterwards, restart the Switch completely.
