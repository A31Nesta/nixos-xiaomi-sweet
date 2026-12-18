# NixOS services required to initialise the SM7150 ADSP.
#
# The root protection domain alone is not sufficient on Sweet: the ADSP
# firmware waits for its sensor protection domain (sensorspd) and trips its
# sensor_process watchdog if it is not served. This is required even when
# userspace IIO sensor support is disabled.
{
  pkgs,
  ...
}: let
  firmwareDir = "${pkgs.firmware-xiaomi-sweet}/share/qcom/sm7150/Xiaomi/sweet";
  registryDir = "/var/lib/hexagonrpcd/sensors/registry";
  fastrpcDeviceUnit = "dev-fastrpc\\x2dadsp.device";

  hexagonrpcd = args: {
    wantedBy = ["multi-user.target"];
    after = ["local-fs.target" fastrpcDeviceUnit];
    requires = [fastrpcDeviceUnit];

    serviceConfig = {
      ExecStart = "${pkgs.hexagonrpc-xiaomi-sweet}/bin/hexagonrpcd ${args} -R ${firmwareDir} -P ${registryDir}";
      Restart = "always";
      RestartSec = "3";
      User = "fastrpc";
      Group = "fastrpc";
      StateDirectory = "hexagonrpcd";
    };
  };
in {
  users = {
    groups.fastrpc = {};
    users.fastrpc = {
      isSystemUser = true;
      group = "fastrpc";
    };
  };

  # Expose FastRPC devices to the dedicated daemon account and let udev create
  # their systemd device units, which the services order against below.
  services.udev.extraRules = ''
    SUBSYSTEM=="misc", KERNEL=="fastrpc-*", OWNER="fastrpc", GROUP="fastrpc", MODE="600", TAG+="systemd"
  '';

  systemd.services.hexagonrpcd-adsp-rootpd =
    hexagonrpcd "-f /dev/fastrpc-adsp -d adsp"
    // {
      description = "Qualcomm ADSP FastRPC server (rootpd)";

      # hexagonrpcd's -P option maps the sensor registry to a writable
      # directory. Seed it from the immutable firmware package once; cp -n
      # preserves registry files subsequently generated on the device.
      serviceConfig.ExecStartPre = [
        "${pkgs.coreutils}/bin/mkdir -p ${registryDir}"
        "${pkgs.coreutils}/bin/cp -rn ${firmwareDir}/sensors/registry/. ${registryDir}/"
      ];
    };

  systemd.services.hexagonrpcd-adsp-sensorspd =
    hexagonrpcd "-f /dev/fastrpc-adsp -d adsp -s"
    // {
      description = "Qualcomm ADSP FastRPC server (sensorspd)";

      # The audio bring-up depends on the root PD being attached before the
      # sensor PD. Keep the two daemons coupled if rootpd is restarted.
      after = [
        "local-fs.target"
        fastrpcDeviceUnit
        "hexagonrpcd-adsp-rootpd.service"
      ];
      requires = [
        fastrpcDeviceUnit
        "hexagonrpcd-adsp-rootpd.service"
      ];
      partOf = ["hexagonrpcd-adsp-rootpd.service"];
    };
}
