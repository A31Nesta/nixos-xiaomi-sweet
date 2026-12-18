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

  # The stock nixpkgs package is upstream hexagonrpc v0.4.0. That version
  # cannot complete SNS_REG_INIT: its virtual filesystem is read-only, its
  # listener is capped at 256 bytes, and unsupported RPC calls tear down the
  # whole reverse tunnel. Use the Surya-tested 0.4.0.100 base plus the six
  # sensor-registry fixes from woodyst/surya-pmos.
  hexagonrpc = prev.hexagonrpc.overrideAttrs (_old: {
    version = "0.4.0.100";
    src = final.fetchurl {
      name = "hexagonrpc-0.4.0.100.tar.gz";
      url = "https://github.com/z3ntu/hexagonrpc/archive/9f987970f9bc3e72081b7966f1a4e766ce6af6f7.tar.gz";
      sha512 = "5cd3fd4463f1b500aa77f0059a45289e317b45b939acc3ba87d036f9c755931231dce8710e41b56e92ea532b0a5c5a3cdea780b2a166c2c9bd64b66a84f75e96";
    };
    sourceRoot = "hexagonrpc-9f987970f9bc3e72081b7966f1a4e766ce6af6f7";
    patches = [
      ../../packages/hexagonrpc/patches/0001-apps_std-fix-strerror-using-wrong-error-source.patch
      ../../packages/hexagonrpc/patches/0002-hexagonfs-add-read-write-support.patch
      ../../packages/hexagonrpc/patches/0003-add-writable-sensor-registry-directory-override.patch
      ../../packages/hexagonrpc/patches/0004-listener-increase-inbuf-capacity.patch
      ../../packages/hexagonrpc/patches/0005-apps_std-implement-frename.patch
      ../../packages/hexagonrpc/patches/0006-listener-dont-kill-connection-on-unsupported-call.patch
    ];
  });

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
