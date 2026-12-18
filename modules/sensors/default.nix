# NixOS module for sensor support on the Redmi Note 10 Pro (sweet).
#
# The ADSP SensorPD must be served whenever the audio ADSP is enabled. It is
# independent of whether the optional IIO userspace proxy is enabled.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.sensors;
  audioEnabled = config.hardware.xiaomi-sweet.audio.enable;

  firmwareDir = "${pkgs.firmware-xiaomi-sweet}/share/qcom/sm7150/Xiaomi/sweet";
  registryDir = "/var/lib/hexagonrpcd-sensors";
in {
  options.hardware.xiaomi-sweet.sensors = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Expose supported Redmi Note 10 Pro sensors through iio-sensor-proxy.

        The ADSP SensorPD FastRPC service is started automatically whenever
        audio support is enabled, because the ADSP firmware needs it during
        initialization. This option only controls the IIO userspace exposure.
      '';
    };
  };

  config = lib.mkMerge [
    # SensorPD is part of normal ADSP startup, not an optional IIO feature.
    (lib.mkIf audioEnabled {
      systemd.services.hexagonrpcd-adsp-sensorspd = {
        description = "Qualcomm ADSP FastRPC server (sensorspd)";
        wantedBy = ["multi-user.target"];
        requires = ["hexagonrpcd-adsp-rootpd.service"];
        after = ["local-fs.target" "hexagonrpcd-adsp-rootpd.service"];
        partOf = ["hexagonrpcd-adsp-rootpd.service"];
        unitConfig.ConditionPathExists = "/dev/fastrpc-adsp";

        serviceConfig = {
          # The firmware package supplies a seed registry. Keep a writable copy
          # in /var/lib so SNS_REG_INIT can create and rename registry entries.
          StateDirectory = "hexagonrpcd-sensors";
          StateDirectoryMode = "0750";
          ExecStartPre = "${pkgs.coreutils}/bin/cp -rn ${firmwareDir}/sensors/registry/. ${registryDir}/";
          ExecStart = "${pkgs.hexagonrpc}/bin/hexagonrpcd -f /dev/fastrpc-adsp -d adsp -s -P ${registryDir} -R ${firmwareDir}";
          Restart = "always";
          RestartSec = "3";
          User = "fastrpc";
          Group = "fastrpc";
        };
      };
    })

    # The optional hardware-facing IIO proxy remains disabled by default.
    (lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = audioEnabled;
          message = ''
            Redmi Note 10 Pro sensor support requires
            hardware.xiaomi-sweet.audio.enable, which creates the FastRPC
            user and configures ADSP device permissions.
          '';
        }
      ];

      hardware.sensor.iio.enable = true;

      # If the proxy starts before the ADSP has registered its sensor service,
      # it exits successfully without exposing sensors. Retry until discovery works.
      systemd.services.iio-sensor-proxy = {
        after = ["hexagonrpcd-adsp-sensorspd.service"];
        requires = ["hexagonrpcd-adsp-sensorspd.service"];
        unitConfig.StartLimitIntervalSec = 0;
        serviceConfig = {
          Restart = "always";
          RestartSec = "5";
        };
      };

      # Enable the SSC accelerometer and proximity backends.
      # The mount matrix comes from the Fairphone 5 port and is unverified.
      services.udev.extraRules = ''
        SUBSYSTEM=="misc", KERNEL=="fastrpc-adsp*", ENV{IIO_SENSOR_PROXY_TYPE}+="ssc-accel ssc-proximity"
      '';
    })
  ];
}
