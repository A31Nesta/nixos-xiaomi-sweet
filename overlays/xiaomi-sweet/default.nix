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

  # Sweet needs a writable copy-up overlay for SensorPD's registry. This is
  # generic HexagonRPC support (fwrite/fsync/remove/rename and -O), not a
  # Surya device patch. Pin the reviewed PR commit rather than a moving branch.
  #
  # The upstream v0.5.0 tag predates the current apps_std method definitions,
  # so use the PR's complete source tree. Its author reports real SensorPD
  # registry writes and passing overlay tests on an SM8750 device; Sweet
  # hardware validation is still required.
  hexagonrpc = prev.hexagonrpc.overrideAttrs (_old: {
    src = builtins.fetchGit {
      url = "https://github.com/xiaquwan1001/hexagonrpc.git";
      ref = "writable-overlay";
      rev = "a23886a1e4b5b62de30b20cf78740af99e360c67";
    };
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
