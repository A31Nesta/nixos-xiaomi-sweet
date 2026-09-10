{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-surya;
in {
  options.hardware.xiaomi-surya = {
    panel = lib.mkOption {
      type = lib.types.enum ["huaxing" "tianma"];
      default = "huaxing";
      description = ''
        Display panel of the device. The device tree has to match it.
      '';
    };

    serial = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Enable USB serial console (ttyGS0) for debugging.

          When enabled, allows access to the device via USB serial connection.
          This is useful for debugging but not needed for normal operation.
        '';
      };

      verbose = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Enable verbose kernel logging for debugging.

          When enabled, sets kernel to output all log messages (ignore_loglevel)
          and configures systemd to use debug log level. This produces significantly
          more logging output, useful for troubleshooting boot issues.
        '';
      };
    };
  };

  imports = [
    ./disk-image.nix
  ];

  config = {
    # Apply the POCO X3 NFC overlay.
    nixpkgs.overlays = [
      (import ../../overlays/xiaomi-surya)
    ];

    # Target architecture for the POCO X3 NFC.
    nixpkgs.hostPlatform = "aarch64-linux";

    # Allow the unfree device firmware.
    nixpkgs.config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) ["xiaomi-surya-firmware"];

    # The custom kernel installs an EFI zboot image for systemd-boot.
    system.boot.loader.kernelFile = "vmlinuz.efi";

    hardware = {
      # Use the matching kernel-built DTB for the bootstrap UKI and later generations.
      deviceTree = {
        enable = true;

        name = "qcom/sm7150-xiaomi-surya-${cfg.panel}.dtb";
        filter = "sm7150-xiaomi-surya-*.dtb";

        # Make the source-only USB-C port dual-role so the phone can charge.
        # The sink PDO is PDO_FIXED(5000, 3000, DUAL_ROLE | USB_COMM | DATA_SWAP).
        overlays = [
          {
            name = "surya-usb-c-sink";
            dtsText = ''
              /dts-v1/;
              /plugin/;

              / {
                compatible = "xiaomi,surya";

                fragment@0 {
                  target-path = "/soc@0/spmi@c440000/pmic@0/typec@1500/connector";
                  __overlay__ {
                    power-role = "dual";
                    try-power-role = "sink";
                    sink-pdos = <0x2601912c>;
                    op-sink-microwatt = <15000000>;
                  };
                };
              };
            '';
          }
        ];
      };

      # Enable redistributable firmware (qca Bluetooth blobs).
      enableRedistributableFirmware = true;
      # Use our custom POCO X3 NFC firmware package (see `overlays/xiaomi-surya`).
      firmware = with pkgs; [
        firmware-xiaomi-surya
      ];
      # Qualcomm firmware must be uncompressed.
      firmwareCompression = "none";
    };

    boot = {
      # Use our custom `sm7150-mainline` kernel (see `overlays/xiaomi-surya`).
      kernelPackages = pkgs.linuxPackagesFor pkgs.kernel-xiaomi-surya;

      initrd = {
        # Firmware for the built-in GPU and touchscreen drivers, which probe in stage 1.
        extraFirmwarePaths = [
          "qcom/a630_sqe.fw"
          "qcom/a630_gmu.bin"
          "qcom/sm7150/xiaomi/surya/a615_zap.mbn"
          "qcom/sm7150/xiaomi/surya/novatek_ts_${cfg.panel}_fw.bin"
        ];

        enable = true;

        # Stage 1 drivers are built into the kernel. Disable default modules
        # (like `ahci`) that don't exist in our custom kernel.
        includeDefaultModules = false;

        # Use systemd-based stage 1.
        systemd = {
          enable = true;

          # The POCO X3 NFC has no TPM, and the kernel omits the TPM drivers.
          tpm2.enable = false;
        };
      };

      # GRUB is not used.
      loader.grub.enable = false;

      # On first boot, perform one-time initialization tasks. This is similar to how
      # `sd-image.nix` handles first-boot setup for SD card images, see:
      # https://github.com/NixOS/nixpkgs/blob/master/nixos/modules/installer/sd-card/sd-image.nix.
      postBootCommands = ''
        # On first boot, register the contents of the initial Nix store.
        if [ -f /nix-path-registration ]; then
          set -euo pipefail
          set -x

          # The repart image includes /nix-path-registration with the database entries
          # for every store path in the initial system closure.
          # Without this step, Nix doesn't know about pre-installed paths and tries to
          # build them, which fails on the device.
          ${config.nix.package.out}/bin/nix-store --load-db < /nix-path-registration

          # nixos-rebuild also requires a "system" profile and an /etc/NIXOS tag.
          touch /etc/NIXOS
          ${config.nix.package.out}/bin/nix-env -p /nix/var/nix/profiles/system --set /run/current-system

          # Prevents this from running on later boots.
          rm -f /nix-path-registration
        fi
      '';

      # Kernel command-line parameters.
      #
      # Important: Console order matters for both the kernel and initrd! Kernel output is
      # sent to every configured console, while the last console becomes `/dev/console`.
      kernelParams =
        lib.mkAfter
        (
          [
            "loglevel=4"

            # The firmware loader is built in, so set its search path here.
            "firmware_class.path=${config.hardware.firmware}/lib/firmware"
          ]
          ++ lib.optionals cfg.serial.enable [
            # Make systemd write stage-1 and stage-2 boot messages to the console.
            "systemd.log_target=console"

            # Add the USB serial console.
            "console=ttyGS0,115200"
          ]
          ++ [
            # Hardware UART serial console, on the headphone jack.
            # See: https://gitlab.postmarketos.org/postmarketOS/pmaports/-/blob/master/device/community/device-xiaomi-surya/deviceinfo.
            "console=ttyMSM0,115200"

            # Framebuffer console; makes boot messages visible on the phone's screen.
            # This is listed last so it becomes the primary console (`/dev/console`).
            "console=tty1"
          ]
          # Add verbose logging options if enabled.
          ++ lib.optionals cfg.serial.verbose [
            # Force ALL kernel log messages to console, including userspace writes to `/dev/kmsg`.
            "ignore_loglevel"
            # Enable debug-level systemd logging.
            "systemd.log_level=debug"
          ]
        );
    };

    # Root filesystem configuration.
    fileSystems."/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
    };

    # The RTC cannot be set, so save the clock offset at shutdown and restore it at boot.
    systemd.packages = [pkgs.swclock-offset];
    systemd.services.swclock-offset-boot = {
      wantedBy = ["sysinit.target"];
      # Exit 2 means no offset has been saved yet.
      serviceConfig.SuccessExitStatus = "2";
    };
    systemd.services.swclock-offset-shutdown.wantedBy = [
      "shutdown.target"
      "reboot.target"
      "halt.target"
    ];

    # Haptics through feedbackd.
    programs.feedbackd.enable = true;

    # Leave short power key presses to the desktop; hold to power off.
    services.logind.settings.Login = {
      HandlePowerKey = "ignore";
      HandlePowerKeyLongPress = "poweroff";
    };

    # Console configuration for serial output.
    console.earlySetup = true;

    # Set getty on both serial consoles for login.
    #
    # `ttyGS0` is the USB serial (only enabled if serial.enable is true).
    systemd.services."serial-getty@ttyGS0" = lib.mkIf cfg.serial.enable {
      enable = true;
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        Restart = "always";
      };
    };

    # `ttyMSM0` is the hardware UART serial.
    systemd.services."serial-getty@ttyMSM0" = {
      enable = true;
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        Restart = "always";
      };
    };
  };
}
