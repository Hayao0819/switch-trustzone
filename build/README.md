# Build tools

[日本語](README.ja.md)

All scripts require Bash 5 and print their options with `-h`.

## Build

```sh
./trusty/sync.sh
./build/build-all.sh
```

Pass `-t optee` to `build-all.sh` to build OP-TEE.

`TZDRAM_SIZE` in `build/env.sh` must match hekate's `TZDRAM_SIZE_CFG`.

To build with Nix:

```sh
nix build .#bl31-trusty
nix build .#image-trusty --override-input lk "path:$PWD/build/out"
nix build .#image-optee
nix build .#hekate
```

The flake pins the same revisions as `tf-a/fork`, `optee/upstream` and `hekate/upstream`. To build the experimental TF-A v2.16 tree, run `./tf-a/build.sh -b upstream`.

## Patch workflow

Each component keeps its patches in subdirectories of `patches/`, one series per topic, applied in the order of the subdirectory names. A component with a single series (OP-TEE and the L4T kernel) keeps its patches directly in `patches/`. Subdirectories ending in `-fork` or `-upstream` apply only to that TF-A base, and `tf-a/patches/00-rewind-upstream` is applied before the fork's commits are replayed onto upstream TF-A.

Edit commits in a patched submodule, then write them back:

```sh
./build/refresh-patches.sh tf-a
./build/refresh-patches.sh -b upstream tf-a
```

A commit goes back to the subdirectory that holds a patch with the same subject, so after renaming a commit or adding one, name its subdirectory with `-d`. TF-A writes the `-upstream` subdirectories from `tf-a/upstream` and the rest from `tf-a/fork`.

The build scripts patch a submodule that is still at its pin. If it holds commits that differ from the patch files, they stop instead of resetting it; run `./build/apply-patches.sh` to start over from the patch files.

## Checks

```sh
nix fmt
nix flake check
```
