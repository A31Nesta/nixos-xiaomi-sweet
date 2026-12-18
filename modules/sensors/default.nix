# NixOS module for sensor support on the Redmi Note 10 Pro
#
# The sensors are exposed by the ADSP Sensor Subsystem Controller through
# `libssc` and the FastRPC device, rather than as kernel-visible IIO devices.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.sensors;

  firmwareDir = "${pkgs.firmware-xiaomi-sweet}/share/qcom/sm7150/Xiaomi/sweet";
in {
  options.hardware.xiaomi-sweet.sensors = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable accelerometer and proximity sensor support for the Redmi Note 10 Pro
        through the Qualcomm Sensor Subsystem Controller.

        Off by default: hexagonrpcd cannot write the sensors registry yet,
        which crashes the ADSP, and audio with it, in a loop.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.hardware.xiaomi-sweet.audio.enable;
        message = ''
          Redmi Note 10 Pro sensor support requires `hardware.xiaomi-sweet.audio.enable`,
          which sets up the FastRPC user and device permissions it runs under.
        '';
      }
    ];

    systemd.services.hexagonrpcd-adsp-sensorspd = {
      description = "Qualcomm ADSP FastRPC server (sensorspd)";
      wantedBy = ["multi-user.target"];
      after = ["local-fs.target"];
      unitConfig.ConditionPathExists = "/dev/fastrpc-adsp";

      serviceConfig = {
        ExecStart = "${pkgs.hexagonrpc}/bin/hexagonrpcd -f /dev/fastrpc-adsp -d adsp -s -R ${firmwareDir}";
        Restart = "always";
        RestartSec = "3";
        User = "fastrpc";
        Group = "fastrpc";
      };
    };

    # Run `iio-sensor-proxy` with its stock SSC backend.
    hardware.sensor.iio.enable = true;

    # If the proxy starts before the ADSP has registered its sensor service, it
    # exits successfully without exposing sensors. Retry until discovery works.
    systemd.services.iio-sensor-proxy = {
      after = ["hexagonrpcd-adsp-sensorspd.service"];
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
  };
}
