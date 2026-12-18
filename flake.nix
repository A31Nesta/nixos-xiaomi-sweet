{
  description = "NixOS on the Xiaomi Redmi Note 10 Pro (sweet)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = {
    self,
    nixpkgs,
    flake-utils,
    ...
  }: let
    nixosModules = rec {
      # Complete non-graphical Redmi Note 10 Pro configuration.
      minimal = {
        imports = [
          ./modules/adsp
          ./modules/audio
          ./modules/bootmac
          ./modules/hardware
          ./modules/ipa
          ./modules/modem
          ./modules/sensors
        ];
      };

      default = minimal;
    };

    # Builds the U-Boot image flashed to Android's `boot` partition.
    # U-Boot requires an Android boot-header-v2 image with a separate DTB.
    mkUbootImage = pkgs: let
      uboot = pkgs.callPackage ./packages/uboot {};
    in
      pkgs.runCommand "uboot-sweet.img" {
        nativeBuildInputs = with pkgs; [android-tools gzip];
      } ''
        gzip --no-name --stdout "${uboot}/u-boot-nodtb.bin" > u-boot-nodtb.bin.gz

        mkbootimg \
          --header_version 2 \
          --kernel u-boot-nodtb.bin.gz \
          --dtb "${uboot}/sm7150-xiaomi-sweet.dtb" \
          --base 0x00000000 \
          --kernel_offset 0x00008000 \
          --ramdisk_offset 0x01000000 \
          --second_offset 0x00000000 \
          --tags_offset 0x00000100 \
          --dtb_offset 0x01f00000 \
          --pagesize 4096 \
          --output "$out"
      '';

    # Returns the repart disk image built by the supplied NixOS configuration.
    mkDiskImage = nixosConfig: nixosConfig.config.system.build.image;
  in
    {
      # One device configuration instead of one per display panel.
      nixosConfigurations.sweet =
        nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";

          modules = [
            nixosModules.minimal
            ./hosts/minimal
          ];
        };
    }
    // flake-utils.lib.eachSystem ["aarch64-linux"] (system: let
      # Nixpkgs for building the example images.
      exampleConfigPkgs = import nixpkgs {
        inherit system;

        config.allowUnfree = true;
      };
    in {
      packages = {
        disk-image-sweet =
          mkDiskImage self.nixosConfigurations.sweet;

        uboot-image-sweet =
          mkUbootImage exampleConfigPkgs;
      };
    })
    // {
      # Reusable library functions.
      lib = {
        inherit mkDiskImage mkUbootImage;
      };

      # NixOS modules for external consumption.
      inherit nixosModules;

      # Separate overlays for custom use cases.
      overlays = let
        xiaomi-sweet = import ./overlays/xiaomi-sweet;
      in {
        inherit xiaomi-sweet;

        default = xiaomi-sweet;
      };
    };
}
