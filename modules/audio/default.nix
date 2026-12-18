# NixOS module for audio support on the Xiaomi Redmi Note 10 Pro (sweet).
#
# This module enables PipeWire and WirePlumber with the Sweet-specific ALSA
# UCM profile. The ADSP FastRPC services and their protection-domain ordering
# are configured separately in modules/adsp.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.audio;
  ucm = "${pkgs.alsa-ucm-conf-xiaomi-sweet}/share/alsa/ucm2";
in {
  options.hardware.xiaomi-sweet.audio = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Enable audio support for the Xiaomi Redmi Note 10 Pro.

        This configures PipeWire, WirePlumber, and the device-specific ALSA
        UCM routes for stereo speaker playback and the internal microphone.
        The mandatory ADSP protection-domain services are managed separately.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Use PipeWire with the Qualcomm-specific WirePlumber configuration.
    services.pulseaudio.enable = lib.mkForce false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;

      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;

      wireplumber.configPackages = [pkgs.wireplumber-config-xiaomi-sweet];
    };

    # Point both audio user services at the Sweet UCM2 profile tree.
    systemd.user.services.pipewire.environment.ALSA_CONFIG_UCM2 = ucm;
    systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = ucm;
  };
}
