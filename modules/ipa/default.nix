# NixOS module for the IPA (IP Accelerator), the modem's data path.
#
# IPA has to finish probing before rmtfs boots the modem: its probe resets the
# IPA block through the secure world, which resets the whole SoC under a
# running modem. The module stays blacklisted so udev cannot autoload it, and
# is loaded explicitly ahead of rmtfs instead.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.xiaomi-surya.ipa;

  bound = "/sys/bus/platform/drivers/ipa/1e40000.ipa";
  pending = "/var/lib/ipa-pending";

  modprobe = "${pkgs.kmod}/bin/modprobe";
  coreutils = "${pkgs.coreutils}/bin";
in {
  options.hardware.xiaomi-surya.ipa = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Load the IPA driver before rmtfs boots the modem.

        Every attempt is guarded: ${pending} is written before loading and
        removed once IPA has stayed up for `settleTime` seconds. A boot that
        dies in between leaves it behind, and later boots skip IPA until it is
        removed by hand.
      '';
    };

    settleTime = lib.mkOption {
      type = lib.types.ints.positive;
      default = 120;
      description = ''
        Seconds IPA has to stay up before the boot counts as having survived it.
      '';
    };
  };

  config = lib.mkMerge [
    {boot.kernelParams = ["modprobe.blacklist=ipa"];}

    (lib.mkIf cfg.enable {
      systemd.services.ipa = {
        description = "IPA driver, set up before the modem boots";
        before = ["rmtfs.service"];
        unitConfig.ConditionPathExists = "!${pending}";

        # Reloading IPA under a running modem resets the SoC.
        restartIfChanged = false;

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStartPre = [
            "${coreutils}/touch ${pending}"
            # Make sure the marker survives a reset.
            "${coreutils}/sync -f /var/lib"
          ];
        };

        script = ''
          ${modprobe} ipa

          for _ in $(seq 100); do
            [ -e ${bound} ] && exit 0
            sleep 0.1
          done

          # Don't let an unfinished probe resume under the running modem.
          echo "IPA did not bind within 10s, unloading it before the modem boots" >&2
          ${modprobe} -r ipa
          exit 1
        '';
      };

      systemd.services.ipa-settled = {
        description = "Record that the boot survived bringing up IPA";
        after = ["ipa.service"];
        wantedBy = ["multi-user.target"];
        # Only clear the marker when IPA came up this boot.
        unitConfig.ConditionPathExists = bound;
        restartIfChanged = false;

        serviceConfig = {
          # Don't hold back multi-user.target while sleeping.
          Type = "simple";
          RemainAfterExit = true;
        };

        script = ''
          sleep ${toString cfg.settleTime}
          ${coreutils}/rm -f ${pending}
          ${coreutils}/sync -f /var/lib
        '';
      };

      # The modem still boots without IPA, just without a data path.
      systemd.services.rmtfs = {
        after = ["ipa.service"];
        wants = ["ipa.service"];
      };
    })
  ];
}
