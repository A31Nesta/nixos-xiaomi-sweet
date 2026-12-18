# Agent Information

This document records the repository-specific constraints and device details for coding agents.

## General Rules

- Ask before doing anything that touches the device irreversibly. Flashing `userdata` erases the installed system and user data; flashing `boot` replaces the bootloader image.
- Do not delete repository files unless asked or after confirming first.
- Prefer changes that can be deployed with `nixos-rebuild --target-host` over changes that require rebuilding and reflashing the installation image.

## Nix

- This is a Nix flake-based project.
- The target and supported build architecture is `aarch64-linux`; cross-compilation is not supported.
- Run `nix flake check` to evaluate the flake outputs before committing.
- Kernel builds take a long time. For boot-chain changes, build `.#packages.aarch64-linux.uboot-image-sweet` first; it is smaller than the complete disk image.

### Finding Package Hashes

When adding a `fetchFromGitHub` or `fetchurl`, calculate the fixed-output hash with `nurl` or Nix's fetch tooling. Do not copy a hash from an unrelated revision.

## Repository Structure

- `flake.nix`: Flake outputs. Defines the `sweet` NixOS configuration, `uboot-image-sweet` and `disk-image-sweet` packages, plus reusable image-building functions.
- `hosts/minimal`: The example host configuration used to build the images.
- `modules/`: NixOS modules for audio, ADSP, boot MAC, hardware, IPA, modem, and optional IIO sensor exposure.
- `packages/`: Device-specific kernel, firmware, U-Boot, ALSA UCM, WirePlumber, clock and HexagonRPCD packages.
- `overlays/xiaomi-sweet`: Nixpkgs overlay exposing the device packages.

## Device Notes

- Target device: Xiaomi Redmi Note 10 Pro 4G, codename `sweet`, Qualcomm SM7150 / Snapdragon 732G.
- Kernel: `Kanishka-Developer/linux`, branch `sweet-7.3`, pinned by commit in `packages/kernel/default.nix`.
- Kernel configuration starts with the postmarketOS SM7150 config and applies the Sweet-specific QRTR and LPASS overrides in `packages/kernel/default.nix`. Keep the QRTR SMD transport built in; it is required for reliable ADSP/QRTR initialisation.
- No display-panel selection is required by this device configuration.
- The device is A-only, so there is no A/B slot handling.
- Erasing the Android `dtbo` partition is part of the documented initial flashing process; a stale vendor overlay can corrupt the mainline device tree.
- `CONFIG_FW_LOADER=y` in the kernel, so NixOS's `/etc/modprobe.d/firmware.conf` is not consulted. The firmware path must be passed through `firmware_class.path` on the kernel command line.
- IPA must finish setting up before the modem boots, and `rmtfs` is what boots the modem. Never load or unload `ipa` while the modem is running: its probe resets the IPA block through the secure world, which can reset the SoC. `modules/ipa` owns this ordering and its guard.
- The ADSP requires both RootPD and SensorPD FastRPC servers. They are configured unconditionally in `modules/adsp`; SensorPD must start after RootPD even when optional IIO sensor exposure is disabled.
- The ADSP sensor firmware writes registry entries. Do not map the firmware package's immutable Nix store registry as writable. The Sweet HexagonRPCD package supports `-P` to use the persistent registry under `/var/lib/hexagonrpcd`, seeded from the firmware bundle on first start.

## Boot Architecture

The initial installation consists of two independent artifacts:

- `mkUbootImage` creates an Android boot-header-v2 image containing compressed U-Boot and the Sweet DTB. It is flashed to the Android `boot` partition and normally remains unchanged across NixOS updates. The DTB is in its own `--dtb` section.
- `mkDiskImage` returns the supplied NixOS configuration's repart image. It is flashed to the outer Android `userdata` partition and contains a nested GPT with an EFI System Partition and a minimized ext4 NixOS root partition.

U-Boot maps the complete outer `userdata` partition as a block device. It discovers systemd-boot on the nested ESP and starts `nixos-bootstrap.efi`. During first boot, systemd-repart expands the inner root partition and systemd-growfs expands ext4 to the remaining `userdata` capacity.

Subsequent `nixos-rebuild boot` operations install the EFI zboot kernel, initrd, DTB, and generation entries on the ESP. The U-Boot image does not need to be rebuilt or reflashed for ordinary NixOS updates.
