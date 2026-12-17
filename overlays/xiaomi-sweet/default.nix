# Nixpkgs overlay to add custom Xiaomi Redmi Note 10 Pro packages.
final: prev: {
  # ALSA UCM2 profiles for the Redmi Note 10 Pro.
  alsa-ucm-conf-xiaomi-sweet =
    final.callPackage ../../packages/alsa-ucm-conf-xiaomi-sweet {};

  # WirePlumber configuration for Qualcomm audio.
  wireplumber-config-xiaomi-sweet =
    final.callPackage ../../packages/wireplumber-config-xiaomi-sweet {};

  # Firmware package for the Redmi Note 10 Pro.
  firmware-xiaomi-sweet =
    final.callPackage ../../packages/firmware {};

  # Custom SM7150 kernel package.
  kernel-xiaomi-sweet =
    final.callPackage ../../packages/kernel {};

  # U-Boot configured for the Redmi Note 10 Pro.
  uboot-xiaomi-sweet =
    final.callPackage ../../packages/uboot {};

  # Keeps the clock across reboots on a device whose RTC cannot be set.
  swclock-offset =
    final.callPackage ../../packages/swclock-offset {};

  # TFTP server over QRTR for Qualcomm modems.
  # 1.2 accepts the vendor firmware paths the modem requests.
  tqftpserv = prev.tqftpserv.overrideAttrs (finalAttrs: _: {
    version = "1.2";

    src = final.fetchFromGitHub {
      owner = "linux-msm";
      repo = "tqftpserv";
      rev = "v${finalAttrs.version}";
      hash = "sha256-tXxiunBMbmHcko4tqgMXvOEZrMeqk4quybV1PukW0U0=";
    };

    postPatch = ''
      substituteInPlace translate.c \
        --replace-fail '"/lib/firmware/"' '"/run/current-system/firmware/"'
    '';
  });
}
