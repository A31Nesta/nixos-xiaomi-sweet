{
  fetchFromGitHub,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "alsa-ucm-conf-xiaomi-sweet";
  version = "0-unstable-2026-05-13";

  # Same SM7150 UCM fork used by the original project.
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

    # Sweet-specific UCM profile.
    install -Dm644 ${./sweet/HiFi.conf} \
      "$out/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf"

    install -Dm644 ${./sweet/Redmi-Note-10-Pro.conf} \
      "$out/share/alsa/ucm2/conf.d/sm8250/Redmi Note 10 Pro.conf"

    # alsa-lib also resolves the card through its long-name identifier.
    ln -s "Redmi Note 10 Pro.conf" \
      "$out/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf"

    runHook postInstall
  '';

  meta = {
    description = "ALSA UCM2 profiles for Xiaomi Redmi Note 10 Pro";
    homepage = "https://github.com/sm7150-mainline/alsa-ucm-conf";
    license = lib.licenses.bsd3;
    maintainers = [];
    platforms = lib.platforms.linux;
  };
}
