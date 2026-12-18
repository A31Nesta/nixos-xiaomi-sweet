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

  # The config sets CONFIG_LOCALVERSION="-sm7150".
  modDirVersion = "${kernelVersion}-sm7150";

  # Kernel source from https://github.com/Kanishka-Developer/linux/tree/sweet-7.3, the tag
  # postmarketOS builds with the config below.
  kernelSrc = fetchFromGitHub {
    owner = "Kanishka-Developer"; # Fork where sweet works properly
    repo = "linux";
    rev = "325b57eb5a1d976ee0d0b01d1c2d8362a313c804"; # Latest in `sweet-7.3` as of 2026-12-17
    hash = "sha256-bVSsOU61TsTcJQgmr/g9tK+l873KONeDbqBG4xfGt08=";
  };

  # Upstream postmarketOS configuration for the SM7150 devices, see:
  # https://gitlab.postmarketos.org/postmarketOS/pmaports/-/blob/main/device/community/linux-postmarketos-qcom-sm7150/config-postmarketos-qcom-sm7150.aarch64.
  pmosConfigFile = builtins.fetchurl {
    url = "https://gitlab.postmarketos.org/postmarketOS/pmaports/-/raw/8449ea7ef9259aa9d05e285b9db7d2d5bc15fc7e/device/community/linux-postmarketos-qcom-sm7150/config-postmarketos-qcom-sm7150.aarch64";
    sha256 = "18db77aq2y3x7l9gxffmdaz4bslgfg2qsj5gbqdm7bcf9ri3fr5i";
  };

  # Parse enabled module and built-in options in the same format as nixpkgs.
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

  # Overrides to the postmarketOS SM7150 base configuration.
  configOverrides = {
    # The Sweet 7.3 SM7150 config fragment requires the QRTR SMD transport
    # built in to avoid an ADSP/QRTR probe race. The generic postmarketOS
    # config otherwise leaves qrtr_smd as a module.
    QRTR = "y";
    QRTR_SMD = "y";
    # Keep the audio voltage-averaged macro driver modular, as in the
    # device-specific SM7150 config fragment.
    SND_SOC_LPASS_VA_MACRO = "m";

    # NixOS firewall support.
    #
    # Enables packet-type matching.
    NETFILTER_XT_MATCH_PKTTYPE = "m";
    # Enables rate limiting.
    NETFILTER_XT_MATCH_LIMIT = "m";
    # Enables recent-connection tracking.
    NETFILTER_XT_MATCH_RECENT = "m";
    # Enables connection-state matching.
    NETFILTER_XT_MATCH_STATE = "m";
  };

  overrideLines =
    lib.mapAttrsToList (
      name: value:
        if value == "n"
        then "# CONFIG_${name} is not set"
        else "CONFIG_${name}=${value}"
    )
    configOverrides;

  # Build-time configuration consumed by the kernel build. The complete postmarketOS
  # config is preserved, and our overrides are appended before `make oldconfig`.
  configfile = runCommand "kernel-config" {} ''
    cat ${pmosConfigFile} > $out
    cat >> $out <<'EOF'
    ${lib.concatStringsSep "\n" overrideLines}
    EOF
  '';

  # Evaluation-time configuration metadata consumed by nixpkgs. This y/m/n summary
  # mirrors the build-time config without realizing and parsing `configfile`.
  mergedConfig =
    pmosConfig
    // lib.mapAttrs' (name: value: lib.nameValuePair "CONFIG_${name}" value) configOverrides;
in
  linuxKernel.manualConfig {
    inherit configfile lib modDirVersion;

    config = mergedConfig;
    features.efiBootStub = true;
    kernelPatches = []; # Not needed in 7.3 forward-port
    src = kernelSrc;
    # Produce the compressed EFI application loaded by systemd-boot.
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
