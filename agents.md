# Agent Information

This document outlines key information needed by coding agents to work in this repository.

## General Rules

- Ask before doing anything that touches the device irreversibly. Flashing `userdata` erases the root filesystem, and flashing `boot` replaces the bootloader.
- Do not delete files from the repo unless asked, or after confirming first.
- Prefer changes that can be deployed with `nixos-rebuild --target-host` over changes that require building and flashing a new image.

## Nix

- This is a Nix flake-based project.
- The build host is `aarch64-linux`, so device images build natively. Cross-compilation is not supported.
- `nix flake check` evaluates every output, including both panels, and is the fastest way to catch a mistake before committing to a long build.
- Kernel builds take a long time. Build `uboot-image-<panel>` first when validating changes to the boot chain, since it is small and gates everything.

### Finding Package Hashes

When adding a `fetchFromGitHub` or `fetchurl`, compute the hash with `nurl`:

```
nix run nixpkgs#nurl -- https://github.com/sm7150-mainline/linux v7.1_rc3 2>/dev/null
```

## Repo Structure

- `flake.nix`: Flake outputs. Defines `nixosConfigurations` and the `uboot-image-*` and `disk-image-*` packages, one of each per panel, plus `mkUbootImage` and `mkDiskImage` for external consumers.
- `hosts/minimal`: The example host configuration the images are built from.
- `modules/`: The NixOS modules, each behind an option under `hardware.xiaomi-surya.*`.
- `packages/`: Device packages, exposed through `overlays/xiaomi-surya`.

## Device Notes

The POCO X3 NFC (`surya`) shipped with two display panels, `huaxing` and `tianma`. The device tree has to match the panel in the device or the screen stays dark, and the panel is not detectable from software. Everything that depends on it is keyed off `hardware.xiaomi-surya.panel`.

The device is A-only, so there is no A/B slot handling.

`fastboot erase dtbo` is required before first boot. This device sets `BOARD_KERNEL_SEPARATED_DTBO`, so its bootloader overlays the contents of the `dtbo` partition onto the device tree it boots, and a stale Android `dtbo` corrupts a mainline tree.

`CONFIG_FW_LOADER=y` in this kernel, so NixOS's `/etc/modprobe.d/firmware.conf` is never consulted and `firmware_class.path` has to be passed on the kernel command line.

IPA must finish setting up before the modem boots, and `rmtfs` is what boots the modem. Never load or unload `ipa` while the modem is running: its probe resets the IPA block through the secure world, which pulls the whole SoC down. `modules/ipa` owns this ordering and the guard around it.

## Boot Architecture

The initial installation consists of two independent artifacts:

- `mkUbootImage` creates an Android boot-header-v2 image containing compressed U-Boot and the matching surya DTB. It is flashed to the Android `boot` partition and normally remains unchanged across NixOS updates. The header version matters: this device's bootloader rejects a header v0 image with the device tree appended to the kernel and drops back to fastboot, so the tree goes in its own `--dtb` section.
- `mkDiskImage` returns the supplied NixOS configuration's repart image. It is flashed to the outer Android `userdata` partition and contains a nested GPT with 15 MiB of padding, a fixed 1 GiB EFI System Partition, and a minimized ext4 NixOS root partition.

U-Boot's preboot environment maps the complete outer `userdata` partition as a block device, which the sm7150-mainline fork already ships in `qcom-phone.env`. It discovers systemd-boot on the nested ESP and starts `nixos-bootstrap.efi`. During first boot, systemd-repart expands the inner root partition and systemd-growfs expands ext4 to the remaining `userdata` capacity.

Subsequent `nixos-rebuild boot` operations install the EFI zboot kernel, initrd, DTB, and generation entries on the ESP. The U-Boot image does not need to be rebuilt or reflashed for ordinary NixOS updates.
