# Nixpkgs overlay to add custom POCO X3 NFC packages.
final: prev: {
  # ALSA UCM2 profiles for the POCO X3 NFC sound card.
  alsa-ucm-conf-xiaomi-surya = final.callPackage ../../packages/alsa-ucm-conf-xiaomi-surya {};

  # WirePlumber configuration for Qualcomm audio on the POCO X3 NFC.
  wireplumber-config-xiaomi-surya = final.callPackage ../../packages/wireplumber-config-xiaomi-surya {};

  # Firmware package for the POCO X3 NFC.
  firmware-xiaomi-surya = final.callPackage ../../packages/firmware {};

  # Custom kernel package for the POCO X3 NFC.
  kernel-xiaomi-surya = final.callPackage ../../packages/kernel {};

  # U-Boot configured for the POCO X3 NFC.
  uboot-xiaomi-surya = final.callPackage ../../packages/uboot {};

  # Keeps the clock across reboots on a device whose RTC cannot be set.
  swclock-offset = final.callPackage ../../packages/swclock-offset {};

  # TFTP server over QRTR for Qualcomm modems.
  # 1.2 accepts the vendor firmware paths the modem requests; nixpkgs is older.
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
