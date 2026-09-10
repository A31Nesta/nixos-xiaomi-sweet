{
  fetchFromGitHub,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "xiaomi-surya-firmware";
  version = "971dfbf9dafb27a235eea04794cfcb501fa80655";

  # Source: https://github.com/sm7150-mainline/firmware-xiaomi-surya.
  # The blobs are already squashed, so no pil-squasher pass is needed.
  src = fetchFromGitHub {
    owner = "sm7150-mainline";
    repo = "firmware-xiaomi-surya";
    rev = "971dfbf9dafb27a235eea04794cfcb501fa80655";
    hash = "sha256-eo5p8tSPbOeUMQaz18qiqhZaS9CRga1tcAk0jIiZhlY=";
  };

  meta = {
    description = "Firmware files for POCO X3 NFC";
    longDescription = ''
      Proprietary firmware files required for POCO X3 NFC hardware components
      including GPU, DSP, modem, WLAN and the touchscreen.
    '';
    homepage = "https://github.com/sm7150-mainline/firmware-xiaomi-surya";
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

    # HexagonFS tree for hexagonrpcd, including the audio calibration data.
    mkdir -p "$out/share"
    cp -r usr/share/. "$out/share/"

    chmod -R u+w "$out"
    find "$out" -type f -exec chmod 0644 {} +

    runHook postInstall
  '';
}
