{
  buildUBoot,
  fetchFromGitHub,
  lib,
  xxd,
  # Panel whose device tree U-Boot is built with.
  panel ? "huaxing",
}: let
  deviceTree = "qcom/sm7150-xiaomi-surya-${panel}";
in
  (buildUBoot {
    version = "2025-12-02";

    # The sm7150-mainline fork, which already maps `userdata` with blkmap.
    src = fetchFromGitHub {
      owner = "sm7150-mainline";
      repo = "u-boot";
      rev = "2025-12-02";
      hash = "sha256-45eqrNtMx90Y1SPueJSY2I4ELbb+OjetSa41IO10Hn0=";
    };

    defconfig = lib.concatStringsSep " " [
      "qcom_defconfig"
      "qcom-phone.config"
      "tauchgang.config"
    ];

    extraMakeFlags = [
      "CONFIG_DEFAULT_DEVICE_TREE=${deviceTree}"
    ];

    extraMeta.platforms = ["aarch64-linux"];

    filesToInstall = [
      "u-boot-nodtb.bin"
      "dts/upstream/src/arm64/${deviceTree}.dtb"
    ];
  })
  .overrideAttrs (oldAttrs: {
    # U-Boot converts `qcom-phone.env` into a C array with xxd.
    nativeBuildInputs = (oldAttrs.nativeBuildInputs or []) ++ [xxd];
  })
