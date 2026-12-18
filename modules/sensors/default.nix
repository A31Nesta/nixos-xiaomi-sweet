# NixOS module for sensor support on the Redmi Note 10 Pro (sweet).
#
# SensorPD is part of the ADSP startup protocol, not merely an optional
# userspace sensor-export feature. It must attach even when iio-sensor-proxy
# is disabled, otherwise sensor_process stalls during initialization.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.sensors;
  audioEnabled = config.hardware.xiaomi-sweet.audio.enable;

  firmwareDir = "${pkgs.firmware-xiaomi-sweet}/share/qcom/sm7150/Xiaomi/sweet";

  sensorpdReady = pkgs.writeShellScript "hexagonrpcd-sensorspd-ready" ''
    exec ${pkgs.systemd}/bin/systemd-notify --ready --status="ADSP SensorPD attached"
  '';
in {
  options.hardware.xiaomi-sweet.sensors = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable iio-sensor-proxy integration for the Sweet accelerometer and
        proximity/ambient-light sensors. The ADSP SensorPD service itself is
        started automatically with audio because the DSP launches sensor_process
        during initialization, independently of this userspace export option.
      '';
    };
  };

  config = lib.mkMerge [
    # SensorPD is required for a healthy ADSP even when no desktop component
    # currently consumes IIO sensors. Order against rootpd's actual attach
    # notification, not just the rootpd process start.
    (lib.mkIf audioEnabled {
      systemd.services.hexagonrpcd-adsp-sensorspd = {
        description = "Qualcomm ADSP FastRPC server (sensorspd)";
        wantedBy = ["multi-user.target"];
        requires = ["hexagonrpcd-adsp-rootpd.service"];
        bindsTo = ["hexagonrpcd-adsp-rootpd.service"];
        after = ["hexagonrpcd-adsp-rootpd.service"];
        partOf = ["hexagonrpcd-adsp-rootpd.service"];
        unitConfig.ConditionPathExists = "/dev/fastrpc-adsp";

        serviceConfig = {
          Type = "notify";
          NotifyAccess = "all";
          TimeoutStartSec = "120";
          StateDirectory = "hexagonrpcd-adsp-sensors";
          StateDirectoryMode = "0750";
          ExecStart = "${pkgs.hexagonrpc}/bin/hexagonrpcd -f /dev/fastrpc-adsp -d adsp -s -p ${sensorpdReady} -R ${firmwareDir} -O /var/lib/hexagonrpcd-adsp-sensors";
          Restart = "always";
          RestartSec = "3";
          User = "fastrpc";
          Group = "fastrpc";
        };
      };
    })

    # This option controls IIO discovery/export only. It must not control
    # whether the ADSP SensorPD is attached.
    (lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = audioEnabled;
          message = ''
            Redmi Note 10 Pro sensor export requires
            hardware.xiaomi-sweet.audio.enable.
          '';
        }
      ];

      hardware.sensor.iio.enable = true;

      systemd.services.iio-sensor-proxy = {
        requires = ["hexagonrpcd-adsp-sensorspd.service"];
        after = ["hexagonrpcd-adsp-sensorspd.service"];
        unitConfig.StartLimitIntervalSec = 0;
        serviceConfig = {
          Restart = "always";
          RestartSec = "5";
        };
      };

      services.udev.extraRules = ''
        SUBSYSTEM=="misc", KERNEL=="fastrpc-adsp*", ENV{IIO_SENSOR_PROXY_TYPE}+="ssc-accel ssc-proximity"
      '';
    })
  ];
}
