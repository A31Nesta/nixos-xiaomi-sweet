# NixOS module for audio support on the POCO X3 NFC.
#
# This module enables playback through the Qualcomm SM7150 audio subsystem
# (speaker only, the UCM profile has no capture devices yet).
# It configures:
# - FastRPC access to the audio DSP firmware files.
# - PipeWire and WirePlumber with Qualcomm-specific settings.
# - POCO X3 NFC ALSA UCM2 profiles.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.audio;

  ucm = "${pkgs.alsa-ucm-conf-xiaomi-sweet}/share/alsa/ucm2";

  # HexagonFS tree served to the DSPs.
  firmwareDir = "${pkgs.firmware-xiaomi-sweet}/share/qcom/sm7150/Xiaomi/sweet";

  hexagonrpcd = args: {
    wantedBy = ["multi-user.target"];
    after = ["local-fs.target"];

    serviceConfig = {
      ExecStart = "${pkgs.hexagonrpc}/bin/hexagonrpcd ${args} -R ${firmwareDir}";
      # The server exits cleanly when the ADSP crashes.
      Restart = "always";
      RestartSec = "3";
      User = "fastrpc";
      Group = "fastrpc";
    };
  };
in {
  options.hardware.xiaomi-sweet.audio = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Enable audio support for the POCO X3 NFC.

        This configures the FastRPC service, PipeWire, WirePlumber, and the
        device-specific ALSA UCM profiles required for playback.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Serve the ADSP root protection domain (audio calibration data).
    systemd.services.hexagonrpcd-adsp-rootpd =
      hexagonrpcd "-f /dev/fastrpc-adsp -d adsp"
      // {
        description = "Qualcomm ADSP FastRPC server (rootpd)";
        unitConfig.ConditionPathExists = "/dev/fastrpc-adsp";
      };

    # The sensors protection domain is served by the sensors module.

    users = {
      groups.fastrpc = {};
      users.fastrpc = {
        isSystemUser = true;
        group = "fastrpc";
      };
    };

    services.udev.extraRules = ''
      SUBSYSTEM=="misc", KERNEL=="fastrpc-*", OWNER="fastrpc", GROUP="fastrpc", MODE="600", TAG+="systemd"
    '';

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

    # Point both audio user services at the POCO X3 NFC UCM2 profile tree.
    systemd.user.services.pipewire.environment.ALSA_CONFIG_UCM2 = ucm;
    systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = ucm;
  };
}
