# Trusty

[日本語](README.ja.md)

BL32 is built from the AOSP `generic-arm64` project.

## Build

```sh
./trusty/sync.sh
./trusty/build.sh
```

Syncing uses the Android `repo` launcher and about 52 GiB of disk space. The build requires Linux x86_64 and Python 3.11 or later.

The default sync uses pinned revisions. Pass `-l` to `trusty/sync.sh` to test the latest upstream branch.
