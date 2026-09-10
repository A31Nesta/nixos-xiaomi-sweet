{
  fetchFromGitHub,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "alsa-ucm-conf-xiaomi-surya";
  version = "0-unstable-2026-05-13";

  # The sm7150-mainline fork of alsa-ucm-conf, at the revision postmarketOS
  # pins. It matches the card name the kernel reports when booted via U-Boot.
  src = fetchFromGitHub {
    owner = "sm7150-mainline";
    repo = "alsa-ucm-conf";
    rev = "4821070589906c1d80c83210639591678c245369";
    hash = "sha256-JPbnykEDQ3hCHq2NcuXl0Wp+vKP9QNJnK/myo0MOivI=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/alsa"
    cp -r ucm2 "$out/share/alsa/"

    runHook postInstall
  '';

  meta = {
    description = "ALSA UCM2 profiles for the POCO X3 NFC sound card";
    homepage = "https://github.com/sm7150-mainline/alsa-ucm-conf";
    license = lib.licenses.bsd3;
    maintainers = [];
    platforms = lib.platforms.linux;
  };
}
