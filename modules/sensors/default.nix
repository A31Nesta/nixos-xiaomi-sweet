# Optional IIO sensor exposure for the Xiaomi Redmi Note 10 Pro.
#
# The ADSP sensors protection domain is started unconditionally by
# modules/adsp. It is required for ADSP firmware initialisation even when
# userspace sensor exposure is disabled.
{
  config,
  lib,
  ...
}: let
  cfg = config.hardware.xiaomi-sweet.sensors;
in {
  options.hardware.xiaomi-sweet.sensors = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Expose the Redmi Note 10 Pro accelerometer and proximity sensor through
        iio-sensor-proxy.

        The ADSP sensors protection domain and writable sensor registry are
        started independently of this option because the firmware requires
        sensorspd during initialisation.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Run iio-sensor-proxy only after the ADSP sensors service is attached.
    hardware.sensor.iio.enable = true;

    systemd.services.iio-sensor-proxy = {
      wants = ["hexagonrpcd-adsp-sensorspd.service"];
      after = ["hexagonrpcd-adsp-sensorspd.service"];
      unitConfig.StartLimitIntervalSec = 0;

      serviceConfig = {
        Restart = "always";
        RestartSec = "5";
      };
    };

    # Enable the SSC accelerometer and proximity backends.
    # The mount matrix comes from the related Sweet port and is unverified.
    services.udev.extraRules = ''
      SUBSYSTEM=="misc", KERNEL=="fastrpc-adsp*", ENV{IIO_SENSOR_PROXY_TYPE}+="ssc-accel ssc-proximity"
    '';
  };
}
