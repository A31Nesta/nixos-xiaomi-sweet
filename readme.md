# NixOS on the Xiaomi Redmi Note 10 Pro

This repository ports NixOS to the Xiaomi Redmi Note 10 Pro (codename `sweet`).

> [!NOTE]
> This port targets vanilla NixOS on the Redmi Note 10 Pro 4G (`sweet`).

The device uses a Qualcomm SM7150 SoC (Snapdragon 732G). The port builds on the work of the [sm7150-mainline](https://github.com/sm7150-mainline) project and the postmarketOS community, who maintain the mainline kernel fork, the U-Boot port, and the firmware and ALSA UCM trees this repository consumes. The kernel, firmware, and device-tree configuration are pinned in this flake; the port targets the `sweet-7.3` kernel branch.

It is adapted from [gian-reto/nixos-fairphone-fp5](https://github.com/gian-reto/nixos-fairphone-fp5), which does the same for the Fairphone 5, and keeps that project's boot architecture and module layout.

<div align="center">
   <img src="./.docs/plasma-mobile.png" alt="App launcher, file manager, settings and system information on a Redmi Note 10 Pro running NixOS with Plasma Mobile" width="800" vspace="10" />
</div>

## Current Status

- Kernel: 7.3.0 ([`Kanishka-Developer/linux@sweet-7.3`](https://github.com/Kanishka-Developer/linux/tree/sweet-7.3)), with the postmarketOS SM7150 configuration

### Supported Hardware

- Audio: the kernel-matched UCM profile configures stereo speaker playback and the internal microphone; NixOS hardware validation is pending
- Battery: Works (capacity from the downstream OCV tables, status from the charger)
- Bluetooth: Firmware loads (pairing untested)
- Camera: Not supported (no sensor drivers)
- Cellular modem: Works (loading IPA occasionally resets the device; the next boot skips it, see `modules/ipa`)
- Charging: Works (USB PD chargers and computers)
- GPU: Works
- Haptics: Works
- Screen: Works
- Sensors: ADSP RootPD and SensorPD are started by default with a writable persistent registry; IIO sensor exposure remains opt-in
- Touchscreen: Works
- Wi-Fi: Works

Untested: calls, SMS, mobile data, GPS, NFC, SD card, USB OTG, suspend and the flashlight. The ADSP service and sensor-registry changes in this branch still need on-device verification.

Note: Hardware was tested with Plasma Mobile. The minimal image boots to a console without a desktop.

## Getting Started

> [!CAUTION]
> Cross-compilation is not supported, so the images have to be built on an `aarch64-linux` host. Because Nix has excellent support for remote builders, the build can also be delegated to a remote `aarch64-linux` builder (see below).

**Prerequisites:**

- A Xiaomi Redmi Note 10 Pro 4G (`sweet`) with an unlocked bootloader.
- An `aarch64-linux` NixOS host to build the images. Other distributions with Nix installed may also work, but have not been tested. Alternatively, use a remote builder from any Nix-enabled system.

**Optional: Set up a Remote Builder**

[nixbuild.net](https://nixbuild.net) works well as a remote builder. It is easy to set up, provides the necessary `aarch64-linux` builders, and caches the builds of each derivation, so subsequent builds are usually fast.

Set up an account and add your SSH public key as described in their [getting started guide](https://docs.nixbuild.net/getting-started/#getting-started). You don't need to make it a builder for your entire NixOS configuration (the guide's "Quick NixOS Configuration" section): set the `programs.ssh.extraConfig` and `programs.ssh.knownHosts` options as described there, and ignore the `nix.distributedBuilds` and `nix.buildMachines` options. This way, you can use the remote builder on demand as needed.

Verify that you can connect to their server over SSH:

```sh
sudo ssh eu.nixbuild.net shell
```

If you can connect, you're ready to use the remote builder to build your images.

### Add the Module to Your NixOS Configuration

The example configuration in this repository is only a starting point. To run your own configuration, import the Sweet NixOS module and expose the two image artifacts for the initial flash:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixos-xiaomi-sweet.url = "github:a31nesta/nixos-xiaomi-sweet";
  };

  outputs = { self, nixpkgs, nixos-xiaomi-sweet, ... }: {
    nixosConfigurations.my-sweet = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        # Import the Redmi Note 10 Pro NixOS module.
        nixos-xiaomi-sweet.nixosModules.default

        # Import your own custom configuration.
        ./hosts/my-sweet/default.nix
      ];
    };

    # Use the `mkUbootImage` and `mkDiskImage` functions provided by this flake to build the boot
    # and disk images from your configuration, so you can flash its first generation with `fastboot`.
    packages.aarch64-linux =
      let
        pkgs = nixpkgs.legacyPackages.aarch64-linux;
      in {
        # U-Boot image for the Android `boot` partition.
        uboot-image = nixos-xiaomi-sweet.lib.mkUbootImage pkgs;

        # Nested GPT image containing the ESP and your complete NixOS system.
        disk-image = nixos-xiaomi-sweet.lib.mkDiskImage
          self.nixosConfigurations.my-sweet;
      };
  };
}
```

### Build and Flash Images

> [!CAUTION]
> Flashing the disk image permanently erases everything in `userdata`, including Android apps, files, and settings. Back up anything you need before continuing.

> [!TIP]
> If you use a remote builder, configure Nix on the phone to use it by default. Otherwise `nixos-rebuild boot` and `nixos-rebuild switch` build locally on the phone, which can take a very long time or fail due to insufficient resources.

1. Build both images from the configuration shown above:

   ```sh
   nix build .#packages.aarch64-linux.uboot-image-sweet --out-link result-uboot
   nix build .#packages.aarch64-linux.disk-image-sweet --out-link result-disk
   ```

   To delegate the builds to nixbuild.net, run:

   ```sh
   nix build .#packages.aarch64-linux.uboot-image-sweet --out-link result-uboot --max-jobs 0 --builders "ssh://eu.nixbuild.net aarch64-linux - 100 1 big-parallel,benchmark" --option builders-use-substitutes true
   nix build .#packages.aarch64-linux.disk-image-sweet --out-link result-disk --max-jobs 0 --builders "ssh://eu.nixbuild.net aarch64-linux - 100 1 big-parallel,benchmark" --option builders-use-substitutes true
   ```

   The flake's example configuration targets `sweet` directly; no panel selection is required.

2. Turn off the phone, then hold Volume Down and Power until the fastboot screen appears.
3. Connect the phone to the build host over USB.
4. From the directory containing `result-uboot` and `result-disk`, start a shell containing the fastboot tools:

   ```sh
   nix shell nixpkgs#android-tools
   ```

5. Flash the images and reboot:

   ```sh
   fastboot flash boot result-uboot
   fastboot erase dtbo
   fastboot flash userdata result-disk/image.raw
   fastboot reboot
   ```

   `fastboot erase dtbo` is required. This device sets `BOARD_KERNEL_SEPARATED_DTBO`, so its bootloader overlays whatever is in the `dtbo` partition onto the device tree it boots. A stale Android `dtbo` corrupts a mainline tree, and the device drops straight back to fastboot.

The first boot may take a while while the root filesystem expands to the available space.

> [!IMPORTANT]
> The screen may flicker or go black for a moment while the display driver takes over from the boot framebuffer. This is expected; wait until the login prompt or desktop appears.

### Restore Android

> [!CAUTION]
> Reinstalling Android erases NixOS and everything in `userdata`. It cannot recover previous Android user data.

Flash a stock MIUI or LineageOS image for `sweet` with fastboot, following that image's own instructions.

## Advanced Usage

In some advanced use cases, you might want to change the process of building the images or customize the packages. You can use the `xiaomi-sweet` overlay provided by this flake directly.

```nix
{
  inputs.nixos-xiaomi-sweet.url = "github:a31nesta/nixos-xiaomi-sweet";

  outputs = { nixpkgs, nixos-xiaomi-sweet, ... }: {
    nixosConfigurations.my-sweet = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        {
          nixpkgs.overlays = [ nixos-xiaomi-sweet.overlays.default ];

          # Sweet-specific packages are available, including:
          # pkgs.kernel-xiaomi-sweet
          # pkgs.firmware-xiaomi-sweet
          # pkgs.uboot-xiaomi-sweet
          # pkgs.hexagonrpc-xiaomi-sweet
          # pkgs.tqftpserv (1.2), pkgs.swclock-offset
        }
        # Your custom configuration...
      ];
    };
  };
}
```

## Development & Contribution

This flake outputs `uboot-image-sweet` and `disk-image-sweet`, built from `./hosts/minimal`. These can be built and flashed as described above. The example user is `a31nesta`; the initial password is `1234` (change it after first boot).

Once the device boots and is reachable over SSH, userspace changes do not need reflashing:

```sh
nixos-rebuild switch --flake .#sweet --target-host a31nesta@<address> --sudo
```

The kernel, its command line, the initrd, and the device tree are part of each generation's systemd-boot entry, so `nixos-rebuild boot` and a reboot apply them too. Only U-Boot changes require flashing the `boot` partition again.

### AI

The development in this repository is partially assisted by AI tools. Contributions made with the help of AI are welcome, provided that they are reviewed and tested by human contributors to ensure quality and correctness.

Coding agents must adhere to the instructions and guidelines outlined in [agents.md](agents.md) when working in this repository.

## Thanks

- The [sm7150-mainline](https://github.com/sm7150-mainline) project, for the kernel fork, the U-Boot port, the firmware tree, and the ALSA UCM profiles that make this device usable at all.
- The postmarketOS community, whose kernel configuration, device packaging, and wiki documentation this port follows closely.
- [gian-reto/nixos-fairphone-fp5](https://github.com/gian-reto/nixos-fairphone-fp5), which this repository is adapted from, and which worked out the U-Boot and nested-GPT boot architecture used here.
- [ungeskriptet/nixos-qcom](https://codeberg.org/ungeskriptet/nixos-qcom), an independent NixOS port to this exact device, which was a valuable reference for the U-Boot build and the Qualcomm userspace services.
