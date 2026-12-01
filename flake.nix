# SPDX-License-Identifier: MIT
{
  description = "A Trusted OS in the TrustZone secure world on a Nintendo Switch";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Same commits as the tf-a/fork, optee/upstream and hekate/upstream submodules; build/lint.sh checks for drift.
    tf-a-src = {
      url = "github:CTCaer/switch-l4t-atf/ed2ef6bed942d06634ff2d065738542ea506c138";
      flake = false;
    };
    optee-src = {
      url = "github:OP-TEE/optee_os/f54190f22611dd5ad5d22546fd4209aa100f56bd";
      flake = false;
    };
    hekate-src = {
      url = "github:CTCaer/hekate/9593272c54f8dc127a5a25f91e1ac90e1be6205d";
      flake = false;
    };

    # Override this input with a directory containing Trusty's lk.bin.
    lk = {
      url = "path:./trusty";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
      treefmt-nix,
      tf-a-src,
      optee-src,
      hekate-src,
      lk,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        inherit (pkgs) lib;

        treefmtEval = treefmt-nix.lib.evalModule pkgs ./treefmt.nix;

        crossGcc = pkgs.pkgsCross.aarch64-multiplatform.buildPackages.gcc;
        crossPrefix = "aarch64-unknown-linux-gnu-";

        # Same order as build/env.sh: attrNames comes back sorted, and the
        # -upstream subdirectories are for the TF-A upstream base.
        patchesIn =
          dir:
          let
            entries = builtins.readDir dir;
            patchesOf =
              d:
              map (n: d + "/${n}") (
                lib.filter (lib.hasSuffix ".patch") (builtins.attrNames (builtins.readDir d))
              );
            series = lib.filter (n: entries.${n} == "directory" && !lib.hasSuffix "-upstream" n) (
              builtins.attrNames entries
            );
          in
          patchesOf dir ++ lib.concatMap (sub: patchesOf (dir + "/${sub}")) series;

        # Must agree with build/env.sh; hekate's TZDRAM_SIZE_CFG has to match too.
        tzdramBase = "0xFF800000";
        tzdramSize = "0x00800000";
        bl31Size = 262144; # BL31_SIZE, U(0x40000) in tegra_def.h
        bl32Base = "0xFF840000";
        bl32Size = "0x007C0000";
        opteeShmemBase = "0xF0000000";
        opteeShmemSize = "0x00200000";

        # Per trusted OS: TF-A dispatcher flags, and a symbol that proves it was linked.
        dispatchers = {
          trusty = {
            flags = [
              "SPD=trusty"
              "TRUSTY_SPD_WITH_GENERIC_SERVICES=1"
            ];
            symbol = "trusty_generic_platform_smc";
          };
          optee = {
            flags = [ "SPD=opteed" ];
            symbol = "opteed_setup";
          };
        };

        mkBl31 =
          os:
          pkgs.stdenv.mkDerivation {
            pname = "switch-bl31-${os}";
            version = "2.6";
            src = tf-a-src;
            patches = patchesIn ./tf-a/patches;

            nativeBuildInputs = [
              crossGcc
              pkgs.gnumake
            ];

            dontConfigure = true;
            enableParallelBuilding = true;

            # EL3 firmware has no runtime for stdenv's hardening features.
            hardeningDisable = [ "all" ];
            # fixupPhase cannot process raw firmware images.
            dontFixup = true;

            makeFlags = [
              "PLAT=tegra"
              "TARGET_SOC=t210"
              "CROSS_COMPILE=${crossPrefix}"
              "RESET_TO_BL31=1"
              "TZDRAM_BASE=${tzdramBase}"
              "TZDRAM_SIZE=${tzdramSize}"
              "TEGRA_BL32_APPENDED=1"
              "TEGRA_SKIP_CONSOLE=1"
              # No .git in the source, so name the pin rather than embed an empty string.
              "BUILD_STRING=ed2ef6be"
            ]
            ++ dispatchers.${os}.flags
            ++ [ "bl31" ];

            doCheck = true;
            checkPhase = ''
              REFERENCE_COUNT=$(${crossPrefix}objdump -d \
                    build/tegra/t210/release/bl31/bl31.elf \
                  | grep -c ${dispatchers.${os}.symbol} || true)
              [ "$REFERENCE_COUNT" -gt 0 ] || { echo "the ${os} dispatcher was compiled out" >&2; exit 1; }
            '';

            installPhase = ''
              mkdir -p $out
              cp build/tegra/t210/release/bl31.bin $out/
              cp build/tegra/t210/release/bl31/bl31.elf $out/
            '';

            meta = {
              description = "TF-A BL31 for the Nintendo Switch, dispatching to ${os} as BL32";
              license = lib.licenses.bsd3;
              platforms = lib.platforms.linux;
            };
          };

        optee = pkgs.stdenv.mkDerivation {
          pname = "switch-optee-os";
          version = "4.11.0";
          src = optee-src;
          patches = patchesIn ./optee/patches;

          nativeBuildInputs = [
            crossGcc
            pkgs.gnumake
            (pkgs.python3.withPackages (p: [
              p.cryptography
              p.pyelftools
            ]))
          ];

          postPatch = "patchShebangs scripts ta";

          dontConfigure = true;
          enableParallelBuilding = true;
          hardeningDisable = [ "all" ];
          dontFixup = true;

          makeFlags = [
            "PLATFORM=tegra210"
            "O=out"
            "CROSS_COMPILE=${crossPrefix}"
            "CROSS_COMPILE64=${crossPrefix}"
            "CFG_TZDRAM_START=${bl32Base}"
            "CFG_TZDRAM_SIZE=${bl32Size}"
            "CFG_SHMEM_START=${opteeShmemBase}"
            "CFG_SHMEM_SIZE=${opteeShmemSize}"
          ];

          installPhase = ''
            mkdir -p $out
            cp out/core/tee-raw.bin out/core/tee.elf $out/
          '';

          meta = {
            description = "OP-TEE OS for the Nintendo Switch";
            license = lib.licenses.bsd2;
            platforms = lib.platforms.linux;
          };
        };

        hekate = pkgs.stdenv.mkDerivation {
          pname = "switch-hekate";
          version = "6.5.5";
          src = hekate-src;
          patches = patchesIn ./hekate/patches;

          nativeBuildInputs = [
            pkgs.gcc-arm-embedded
            pkgs.gnumake
            pkgs.which
          ];

          dontConfigure = true;
          enableParallelBuilding = true;
          hardeningDisable = [ "all" ];
          dontFixup = true;

          installPhase = ''
            mkdir -p $out
            cp output/hekate.bin $out/
            cp output/nyx.bin $out/nyx-tz.bin
          '';

          meta = {
            description = "Second-stage hekate payload with an 8 MiB TZDRAM";
            license = lib.licenses.gpl2Only;
            platforms = lib.platforms.linux;
          };
        };

        mkImage =
          os: bl31: bl32Image:
          pkgs.runCommand "switch-bl31-${os}.bin" { } ''
            if [ ! -f ${bl32Image} ]; then
              echo "${bl32Image} does not exist" >&2
              exit 1
            fi

            BL31_SIZE_ACTUAL=$(stat -c %s ${bl31}/bl31.bin)
            if [ "$BL31_SIZE_ACTUAL" -gt ${toString bl31Size} ]; then
              echo "bl31.bin is $BL31_SIZE_ACTUAL bytes, over BL31_SIZE ${toString bl31Size}" >&2
              exit 1
            fi

            mkdir -p $out
            cp ${bl31}/bl31.bin $out/bl31-${os}.bin
            chmod +w $out/bl31-${os}.bin
            truncate -s ${toString bl31Size} $out/bl31-${os}.bin
            cat ${bl32Image} >> $out/bl31-${os}.bin
          '';

        bl31-trusty = mkBl31 "trusty";
        bl31-optee = mkBl31 "optee";

        codeTools = [
          pkgs.shellcheck
          pkgs.cppcheck
          pkgs.statix
          pkgs.deadnix
          pkgs.markdownlint-cli
          pkgs.editorconfig-checker
        ];
        buildTools = [
          crossGcc
          pkgs.gcc-arm-embedded
          pkgs.gnumake
          pkgs.git
          pkgs.gitRepo # `repo`, for trusty/sync.sh
          # Trusty's build.py needs >= 3.11; OP-TEE's scripts need the two modules.
          (pkgs.python312.withPackages (p: [
            p.cryptography
            p.pyelftools
          ]))
          pkgs.bc
          pkgs.dtc
          pkgs.openssl # TF-A v2.16 calls it while building
          pkgs.ubootTools # mkimage, for the L4T uImage
          pkgs.kmod # depmod
        ];
      in
      {
        packages = {
          inherit
            bl31-trusty
            bl31-optee
            optee
            hekate
            ;
          image-trusty = mkImage "trusty" bl31-trusty "${lk}/lk.bin";
          image-optee = mkImage "optee" bl31-optee "${optee}/tee-raw.bin";
          default = bl31-trusty;
        };

        # QEMU's build inputs build the emulator; tegra_qemu's SE model also links libgcrypt.
        devShells.default = pkgs.mkShell {
          inputsFrom = [ pkgs.qemu ];
          packages =
            codeTools
            ++ [ treefmtEval.config.build.wrapper ]
            ++ buildTools
            ++ [
              pkgs.libgcrypt
              pkgs.curl
              pkgs.dosfstools
              pkgs.e2fsprogs
              pkgs.glib.dev # glib-compile-schemas
              pkgs.mtools
              pkgs.p7zip
              pkgs.unzip
              pkgs.util-linux
            ];
        };

        checks.formatting = treefmtEval.config.build.check self;

        checks.lint = pkgs.runCommand "lint" { nativeBuildInputs = codeTools; } ''
          cd ${self}
          bash ./build/lint.sh -n
          touch $out
        '';

        formatter = treefmtEval.config.build.wrapper;
      }
    );
}
