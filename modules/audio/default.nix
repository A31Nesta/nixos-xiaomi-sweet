# NixOS module for audio support on the Xiaomi Redmi Note 10 Pro (sweet).
#
# This module enables playback through the Qualcomm SM7150 audio subsystem.
# It configures:
# - FastRPC access to the audio DSP firmware files.
# - PipeWire and WirePlumber with Qualcomm-specific settings.
# - Sweet-specific ALSA UCM2 profiles.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.audio;
  ucm = "${pkgs.alsa-ucm-conf-xiaomi-sweet}/share/alsa/ucm2";

  # HexagonFS tree served to the ADSP.
  firmwareDir = "${pkgs.firmware-xiaomi-sweet}/share/qcom/sm7150/Xiaomi/sweet";

  # hexagonrpcd starts -p clients only after INIT_ATTACH has succeeded.
  # Use that callback as the systemd readiness signal so sensorspd cannot race
  # rootpd and attach to the ADSP first (see sm7150-mainline/linux#65).
  rootpdReady = pkgs.writeShellScript "hexagonrpcd-rootpd-ready" ''
    exec ${pkgs.systemd}/bin/systemd-notify --ready --status="ADSP rootpd attached"
  '';

  hexagonrpcd = args: {
    wantedBy = ["multi-user.target"];
    after = ["local-fs.target"];

    serviceConfig = {
      Type = "notify";
      NotifyAccess = "all";
      TimeoutStartSec = "120";
      ExecStart = "${pkgs.hexagonrpc}/bin/hexagonrpcd ${args} -R ${firmwareDir}";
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
        Enable audio support for the Xiaomi Redmi Note 10 Pro.

        This configures the ADSP root protection domain, PipeWire, WirePlumber,
        and the device-specific ALSA UCM profiles required for playback.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Serve the ADSP root protection domain (audio calibration and DSP files).
    # systemd waits for INIT_ATTACH to succeed before considering this unit ready.
    systemd.services.hexagonrpcd-adsp-rootpd =
      hexagonrpcd "-f /dev/fastrpc-adsp -d adsp -p ${rootpdReady}"
      // {
        description = "Qualcomm ADSP FastRPC server (rootpd)";
        unitConfig.ConditionPathExists = "/dev/fastrpc-adsp";
      };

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

    # Point both audio user services at the Sweet UCM2 profile tree.
    systemd.user.services.pipewire.environment.ALSA_CONFIG_UCM2 = ucm;
    systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = ucm;
  };
}
