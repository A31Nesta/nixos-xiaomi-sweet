# Nixpkgs overlay to add custom Xiaomi Redmi Note 10 Pro packages.
final: prev: {
  # ALSA UCM2 profiles for the Redmi Note 10 Pro.
  alsa-ucm-conf-xiaomi-sweet =
    final.callPackage ../../packages/alsa-ucm-conf-xiaomi-sweet {};

  # WirePlumber configuration for Qualcomm audio.
  wireplumber-config-xiaomi-sweet =
    final.callPackage ../../packages/wireplumber-config-xiaomi-sweet {};

  # HexagonRPCD with writable sensor-registry support required by Sweet's ADSP.
  hexagonrpc-xiaomi-sweet = prev.hexagonrpc.overrideAttrs (old: {
    pname = "hexagonrpc-xiaomi-sweet";
    version = "0.4.0.100";

    # Pin the tested userspace base and its corresponding patch series.
    src = final.fetchurl {
      url = "https://github.com/z3ntu/hexagonrpc/archive/9f987970f9bc3e72081b7966a1f4e766ce6af6f7.tar.gz";
      hash = "sha512-XNP9RGPxtQCqd/AFmkUonjF7Rbk5rMO6h9A2+cdVkxIx3OhxDkG1bpLqUysKXFo83qeAsqFmwsm9ZLZqhPdelg==";
    };

    patches = [
      ../../packages/hexagonrpc-xiaomi-sweet/patches/0001-apps_std-fix-strerror-using-wrong-error-source.patch
      ../../packages/hexagonrpc-xiaomi-sweet/patches/0002-hexagonfs-add-read-write-support.patch
      ../../packages/hexagonrpc-xiaomi-sweet/patches/0003-add-writable-sensor-registry-directory-override.patch
      ../../packages/hexagonrpc-xiaomi-sweet/patches/0004-listener-increase-inbuf-capacity.patch
      ../../packages/hexagonrpc-xiaomi-sweet/patches/0005-apps_std-implement-frename.patch
      ../../packages/hexagonrpc-xiaomi-sweet/patches/0006-listener-dont-kill-connection-on-unsupported-call.patch
    ];

    meta = old.meta // {
      description = "Qualcomm Hexagon DSP daemon with writable sensor-registry support for SM7150";
    };
  });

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
