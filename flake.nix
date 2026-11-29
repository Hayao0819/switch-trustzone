# SPDX-License-Identifier: MIT
{
  description = "Google Trusty in the TrustZone secure world on a Nintendo Switch";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Same commits as the tf-a/fork and hekate/upstream submodules; build/lint.sh checks for drift.
    tf-a-src = {
      url = "github:CTCaer/switch-l4t-atf/ed2ef6bed942d06634ff2d065738542ea506c138";
      flake = false;
    };

    hekate-src = {
      url = "github:CTCaer/hekate/9593272c54f8dc127a5a25f91e1ac90e1be6205d";
      flake = false;
    };

    # Override this input with a directory containing lk.bin.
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
      hekate-src,
      lk,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        inherit (pkgs) lib;

        treefmtEval = treefmt-nix.lib.evalModule pkgs ./treefmt.nix;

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

        bl31 = pkgs.stdenv.mkDerivation {
          pname = "switch-bl31";
          version = "2.6";
          src = tf-a-src;
          patches = patchesIn ./tf-a/patches;

          nativeBuildInputs = [
            pkgs.pkgsCross.aarch64-multiplatform.buildPackages.gcc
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
            "CROSS_COMPILE=aarch64-unknown-linux-gnu-"
            "RESET_TO_BL31=1"
            "TZDRAM_BASE=${tzdramBase}"
            "TZDRAM_SIZE=${tzdramSize}"
            "SPD=trusty"
            "TRUSTY_SPD_WITH_GENERIC_SERVICES=1"
            "TEGRA_BL32_APPENDED=1"
            "TEGRA_SKIP_CONSOLE=1"
            # No .git in the source, so name the pin rather than embed an empty string.
            "BUILD_STRING=ed2ef6be"
            "bl31"
          ];

          doCheck = true;
          checkPhase = ''
            REFERENCE_COUNT=$(aarch64-unknown-linux-gnu-objdump -d \
                  build/tegra/t210/release/bl31/bl31.elf \
                | grep -c trusty_generic_platform_smc || true)
            [ "$REFERENCE_COUNT" -gt 0 ] || { echo "trusty SPD was compiled out" >&2; exit 1; }
          '';

          installPhase = ''
            mkdir -p $out
            cp build/tegra/t210/release/bl31.bin $out/
            cp build/tegra/t210/release/bl31/bl31.elf $out/
          '';

          meta = {
            description = "TF-A BL31 for the Nintendo Switch, with Trusty as BL32";
            license = lib.licenses.bsd3;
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
          '';

          meta = {
            description = "Second-stage hekate payload with an 8 MiB TZDRAM";
            license = lib.licenses.gpl2Only;
            platforms = lib.platforms.linux;
          };
        };

        image = pkgs.runCommand "switch-bl31-trusty.bin" { } ''
          if [ ! -f ${lk}/lk.bin ]; then
            echo "the lk input does not contain lk.bin" >&2
            exit 1
          fi

          BL31_SIZE_ACTUAL=$(stat -c %s ${bl31}/bl31.bin)
          if [ "$BL31_SIZE_ACTUAL" -gt ${toString bl31Size} ]; then
            echo "bl31.bin is $BL31_SIZE_ACTUAL bytes, over BL31_SIZE ${toString bl31Size}" >&2
            exit 1
          fi

          mkdir -p $out
          cp ${bl31}/bl31.bin $out/bl31-trusty.bin
          chmod +w $out/bl31-trusty.bin
          truncate -s ${toString bl31Size} $out/bl31-trusty.bin
          cat ${lk}/lk.bin >> $out/bl31-trusty.bin
        '';

        codeTools = [
          pkgs.shellcheck
          pkgs.cppcheck
          pkgs.statix
          pkgs.deadnix
          pkgs.markdownlint-cli
          pkgs.editorconfig-checker
        ];
      in
      {
        packages = {
          inherit bl31 image hekate;
          default = bl31;
        };

        devShells.default = pkgs.mkShell {
          packages = codeTools ++ [
            treefmtEval.config.build.wrapper
            pkgs.pkgsCross.aarch64-multiplatform.buildPackages.gcc
            pkgs.gcc-arm-embedded
            pkgs.gnumake
            pkgs.git
            pkgs.gitRepo # `repo`, for trusty/sync.sh
            pkgs.python312 # Trusty's build.py needs >= 3.11
            pkgs.bc
            pkgs.dtc
            pkgs.openssl # TF-A v2.16 calls it while building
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
