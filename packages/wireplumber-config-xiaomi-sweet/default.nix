{
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "wireplumber-config-xiaomi-sweet";
  version = "1.0";

  src = ./.;

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 51-qcom.conf \
      "$out/share/wireplumber/wireplumber.conf.d/51-qcom.conf"

    runHook postInstall
  '';

  meta = {
    description = "WirePlumber configuration for Qualcomm audio on Xiaomi Redmi Note 10 Pro";
    longDescription = ''
      Configures the audio format, sample rate, and period parameters
      required by the Redmi Note 10 Pro Qualcomm audio subsystem.
    '';
    license = lib.licenses.mit;
    maintainers = [];
    platforms = lib.platforms.linux;
  };
}
