# SD installation

[日本語](installing.ja.md)

Back up the SD card before starting.

Mount the SD card directly or connect it through hekate's USB Mass Storage (UMS) mode.

## Install

After building the project, run:

```sh
./build/install-sd.sh [-t trusty|optee] [-e entry-name] [-f template-entry] [-i root-label] <mount-point>
```

The entry name (`-e`) defaults to `ubuntu-jammy-repo`. New entries use an existing entry as a template. If `-f` is not given, the script selects the first entry under `switchroot/` that contains `uImage`. The new entry's ini looks for the same root partition label as the template's entry, such as `SWR-NOB` for Ubuntu 24.04, and `-i` overrides it.

Existing files are moved to `<name>.bak` the first time they are replaced. The script stops if it finds a symbolic link and reads written files back with `O_DIRECT` for verification. If an operation fails, it prints the paths written up to that point.

Select **Payloads → hekate-8m.bin** from the first-stage hekate menu to boot Ubuntu automatically. To open the second-stage menu, hold VOL- during the `bootwait` window.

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

Restore `switchroot/<entry>/bl31.bin` and `bootloader/payloads/hekate-8m.bin` from their `.bak` copies. If the installer created the entry, remove that entry directory instead. Remove `bootloader/ini-tz/L4T-<entry>.ini` and `bootloader/hekate_ipl-tz.ini` only if they did not exist before installation, then cold boot from the first-stage payload.

`reboot-to-payload` starts the hekate copy stored in eMMC. To use a different first-stage payload, power the console off completely and inject it over USB.
