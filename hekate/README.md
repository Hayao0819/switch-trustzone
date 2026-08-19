# hekate

[日本語](README.ja.md)

The build is based on [CTCaer/hekate](https://github.com/CTCaer/hekate) v6.5.3. The second-stage hekate uses 8 MiB of TZDRAM and a separate menu, allowing existing 1 MiB entries to remain on the same SD card. It retains the SECFW carveout required for SC7 suspend.

Build with devkitARM:

```sh
./hekate/build.sh
```
