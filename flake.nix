{
  description = "NixOS on the Xiaomi POCO X3 NFC (surya)";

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
    # Display panels the POCO X3 NFC shipped with.
    panels = ["huaxing" "tianma"];

    nixosModules = rec {
      # Complete non-graphical POCO X3 NFC configuration.
      minimal = {
        imports = [
          ./modules/audio
          ./modules/bootmac
          ./modules/hardware
          ./modules/ipa
          ./modules/modem
          ./modules/sensors
        ];
      };

      # Use `minimal` as the default module.
      default = minimal;
    };

    # Builds the U-Boot image flashed to the Android `boot` partition.
    # The bootloader only accepts a header v2 image with a separate DTB.
    mkUbootImage = pkgs: panel: let
      uboot = pkgs.callPackage ./packages/uboot {inherit panel;};
    in
      pkgs.runCommand "uboot-${panel}.img" {
        nativeBuildInputs = with pkgs; [android-tools gzip];
      } ''
        gzip --no-name --stdout "${uboot}/u-boot-nodtb.bin" > u-boot-nodtb.bin.gz

        mkbootimg \
          --header_version 2 \
          --kernel u-boot-nodtb.bin.gz \
          --dtb "${uboot}/sm7150-xiaomi-surya-${panel}.dtb" \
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
      # Device configurations, one per panel.
      nixosConfigurations =
        nixpkgs.lib.genAttrs panels
        (panel:
          nixpkgs.lib.nixosSystem {
            system = "aarch64-linux";

            modules = [
              nixosModules.minimal
              ./hosts/minimal
              {hardware.xiaomi-surya.panel = panel;}
            ];
          });
    }
    // flake-utils.lib.eachSystem ["aarch64-linux"] (system: let
      # Nixpkgs for building test images.
      exampleConfigPkgs = import nixpkgs {
        inherit system;

        config.allowUnfree = true;
      };
    in {
      packages = nixpkgs.lib.listToAttrs (nixpkgs.lib.concatMap (panel: [
          (nixpkgs.lib.nameValuePair "disk-image-${panel}"
            (mkDiskImage self.nixosConfigurations.${panel}))
          (nixpkgs.lib.nameValuePair "uboot-image-${panel}"
            (mkUbootImage exampleConfigPkgs panel))
        ])
        panels);
    })
    // {
      # Reusable library functions.
      lib = {
        inherit mkDiskImage mkUbootImage;
      };

      # NixOS modules for external consumption.
      inherit nixosModules;

      # Separate overlays for more custom use cases.
      overlays = let
        xiaomi-surya = import ./overlays/xiaomi-surya;
      in {
        inherit xiaomi-surya;

        # Export `xiaomi-surya` as the default overlay.
        default = xiaomi-surya;
      };
    };
}
