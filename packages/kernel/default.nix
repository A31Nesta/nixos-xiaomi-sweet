{
  fetchFromGitHub,
  lib,
  linuxKernel,
  runCommand,
  stdenv,
  ...
}: let
  # Note: Keep this in sync with the Makefile in the pinned
  # https://github.com/Kanishka-Developer/linux/tree/sweet-7.3 source.
  kernelVersion = "7.3.0";
  modDirVersion = "${kernelVersion}-sm7150";

  # Sweet-aware mainline kernel source, pinned to the tested 7.3 forward-port.
  kernelSrc = fetchFromGitHub {
    owner = "Kanishka-Developer";
    repo = "linux";
    rev = "325b57eb5a1d976ee0d0b01d1c2d8362a313c804";
    hash = "sha256-bVSsOU61TsTcJQgmr/g9tK+l873KONeDbqBG4xfGt08=";
  };

  # Upstream postmarketOS configuration for the SM7150 devices.
  pmosConfigFile = builtins.fetchurl {
    url = "https://gitlab.postmarketos.org/postmarketOS/pmaports/-/raw/8449ea7ef9259aa9d05e285b9db7d2d5bc15fc7e/device/community/linux-postmarketos-qcom-sm7150/config-postmarketos-qcom-sm7150.aarch64";
    sha256 = "18db77aq2y3x7l9gxffmdaz4bslgfg2qsj5gbqdm7bcf9ri3fr5i";
  };

  parseConfig = content: let
    parseLine = line: let
      match = builtins.match "(CONFIG_[^=]+)=([ym])" line;
    in
      lib.optional (match != null) {
        name = builtins.elemAt match 0;
        value = builtins.elemAt match 1;
      };
  in
    builtins.listToAttrs (lib.concatMap parseLine (lib.splitString "\n" content));

  pmosConfig = parseConfig (builtins.readFile pmosConfigFile);

  configOverrides = {
    # NixOS firewall support.
    NETFILTER_XT_MATCH_PKTTYPE = "m";
    NETFILTER_XT_MATCH_LIMIT = "m";
    NETFILTER_XT_MATCH_RECENT = "m";
    NETFILTER_XT_MATCH_STATE = "m";

    # Required by the Sweet audio/QRTR additions in the 7.3 kernel tree
    # (sm7150-mainline/linux#65). manualConfig uses pmosConfig above, not
    # arch/arm64/configs/sm7150.config, so carry these options explicitly.
    QRTR_SMD = "y";
    SND_SOC_LPASS_VA_MACRO = "m";
  };

  overrideLines =
    lib.mapAttrsToList (
      name: value:
        if value == "n"
        then "# CONFIG_${name} is not set"
        else "CONFIG_${name}=${value}"
    )
    configOverrides;

  configfile = runCommand "kernel-config" {} ''
    cat ${pmosConfigFile} > $out
    cat >> $out <<'EOF'
    ${lib.concatStringsSep "\n" overrideLines}
    EOF
  '';

  mergedConfig =
    pmosConfig
    // lib.mapAttrs' (name: value: lib.nameValuePair "CONFIG_${name}" value) configOverrides;
in
  linuxKernel.manualConfig {
    inherit configfile lib modDirVersion;
    config = mergedConfig;
    features.efiBootStub = true;
    kernelPatches = [
      {
        name = "q6dsp-lpass-set-drvdata-before-clock-registration";
        patch = ./patches/0001-q6dsp-lpass-set-drvdata-before-clock-registration.patch;
      }
      {
        name = "pm-clk-propagate-resume-errors";
        patch = ./patches/0002-pm-clk-propagate-resume-errors.patch;
      }
    ];
    src = kernelSrc;
    target = "vmlinuz.efi";
    stdenv = stdenv.override {
      hostPlatform =
        stdenv.hostPlatform
        // {
          linux-kernel =
            stdenv.hostPlatform.linux-kernel
            // {
              target = "vmlinuz.efi";
              installTarget = "zinstall";
            };
        };
    };
    version = kernelVersion;
  }
