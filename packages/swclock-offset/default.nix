{
  coreutils,
  fetchFromGitLab,
  lib,
  makeWrapper,
  stdenv,
}:
stdenv.mkDerivation {
  pname = "swclock-offset";
  version = "2.6-unstable-2025-12-03";

  # The revision nixos-qcom packages, which includes the systemd units.
  src = fetchFromGitLab {
    domain = "gitlab.postmarketos.org";
    owner = "ungeskriptet";
    repo = "swclock-offset";
    rev = "0cd87f6b1b687b71c4990722cac357f1c5ba4058";
    hash = "sha256-SO8PrSZ5/3g8lRprEVY0Rbao2XSwLpqprQ3hPtOuP70=";
  };

  dontBuild = true;

  nativeBuildInputs = [makeWrapper];

  # The Makefile points the units' ExecStart at $(prefix)/bin.
  installFlags = ["prefix=$(out)"];

  # Skip the OpenRC scripts.
  installTargets = ["bin" "systemd"];

  postInstall = ''
    for bin in "$out"/bin/*; do
      wrapProgram "$bin" --prefix PATH : ${lib.makeBinPath [coreutils]}
    done
  '';

  meta = {
    description = "Save and restore time on devices with read-only real-time clocks";
    homepage = "https://gitlab.postmarketos.org/postmarketOS/swclock-offset";
    license = lib.licenses.gpl3Plus;
    maintainers = [];
    platforms = lib.platforms.linux;
    mainProgram = "swclock-offset-boot";
  };
}
