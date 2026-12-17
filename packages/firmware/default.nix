{
  fetchFromGitHub,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "xiaomi-sweet-firmware";
  version = "5a42e6546fc748a12a59d3f9e72be4a53e8dd931";

  # Source: sm7150-mainline/firmware-xiaomi-sweet.
  src = fetchFromGitHub {
    owner = "sm7150-mainline";
    repo = "firmware-xiaomi-sweet";
    rev = "5a42e6546fc748a12a59d3f9e72be4a53e8dd931";
    hash = "sha256-4qDIQNonR+Qo36EkxcQnxf1HxsSCPhxuyR0pykwVCTc=";
  };

  meta = {
    description = "Firmware files for Xiaomi Redmi Note 10 Pro";
    longDescription = ''
      Proprietary firmware required for Xiaomi Redmi Note 10 Pro
      hardware components including GPU, DSP, modem, WLAN and sensors.
    '';
    homepage = "https://github.com/sm7150-mainline/firmware-xiaomi-sweet";
    license = lib.licenses.unfree;
    maintainers = [];
    platforms = lib.platforms.linux;
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    # Kernel firmware.
    mkdir -p "$out/lib/firmware"
    cp -r usr/lib/firmware/. "$out/lib/firmware/"

    # HexagonFS tree for hexagonrpcd, including audio calibration and
    # sensors registry data.
    mkdir -p "$out/share"
    cp -r usr/share/. "$out/share/"

    chmod -R u+w "$out"
    find "$out" -type f -exec chmod 0644 {} +

    runHook postInstall
  '';
}
