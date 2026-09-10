{
  fetchFromGitHub,
  lib,
  linuxKernel,
  runCommand,
  stdenv,
  ...
}: let
  # Note: Keep this in sync with the Makefile in the pinned
  # https://github.com/sm7150-mainline/linux source.
  kernelVersion = "7.1.0-rc3";

  # The config sets CONFIG_LOCALVERSION="-sm7150".
  modDirVersion = "${kernelVersion}-sm7150";

  # Kernel source from https://github.com/sm7150-mainline/linux, the tag
  # postmarketOS builds with the config below.
  kernelSrc = fetchFromGitHub {
    owner = "sm7150-mainline";
    repo = "linux";
    rev = "v7.1_rc3";
    hash = "sha256-FqXHePn8cAAk3kgM3FmE5ulylLVWNYefKUjXHgJcReU=";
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
    kernelPatches = [
      {
        # Describe Bluetooth as WCN3990, so btqca loads the right firmware.
        name = "dts-surya-wcn3990-bluetooth";
        patch = ./patches/dts-surya-wcn3990-bluetooth.patch;
      }
      {
        # Battery OCV tables, internal resistance and charger link.
        name = "dts-surya-battery-ocv";
        patch = ./patches/dts-surya-battery-ocv.patch;
      }
      {
        # Battery capacity from the OCV tables and status from the charger.
        name = "qcom-qg-ocv-capacity-status";
        patch = ./patches/qcom-qg-ocv-capacity-status.patch;
      }
    ];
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
