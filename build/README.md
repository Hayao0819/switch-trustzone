# Build tools

[日本語](README.ja.md)

All scripts require Bash 5.

## Build

```sh
./trusty/sync.sh
./build/build-all.sh
```

`TZDRAM_SIZE` in `build/env.sh` must match hekate's `TZDRAM_SIZE_CFG`.

To build TF-A with Nix:

```sh
nix build .#bl31
nix build .#image --override-input lk "path:$PWD/build/out"
```

The flake pins the same revision as `tf-a/fork`. Set `TFA_BASE=upstream` to build the experimental TF-A v2.14 tree.

## Patch workflow

Edit commits in a patched submodule, then regenerate its patch set:

```sh
./build/refresh-patches.sh tf-a
```

This replaces every existing patch for that component. TF-A patches are generated from `tf-a/fork`.

## Checks

```sh
nix fmt
nix flake check
```
