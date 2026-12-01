# Build tools

[日本語](README.ja.md)

The scripts run on Bash 5. See `-h` for their options.

## Build

```sh
./trusty/sync.sh
./build/build-all.sh
```

Pass `-t optee` to `build-all.sh` to build OP-TEE. To build with TF-A v2.16, use `./tf-a/build.sh -b upstream`.

If you change `TZDRAM_SIZE` in `build/env.sh`, set hekate's `TZDRAM_SIZE_CFG` to the same value.

Nix can build them too:

```sh
nix build .#bl31-trusty
nix build .#image-trusty --override-input lk "path:$PWD/build/out"
nix build .#image-optee
nix build .#hekate
```

## Updating patches

Edit commits in a patched submodule, then write them back to the patch files:

```sh
./build/refresh-patches.sh tf-a
./build/refresh-patches.sh -b upstream tf-a
```

After adding a commit or changing a subject, name its subdirectory with `-d`.

The build scripts stop if a submodule holds commits that differ from the patch files. Run `./build/apply-patches.sh` to start over from the patch files.

## Checks

```sh
nix fmt
nix flake check
```
