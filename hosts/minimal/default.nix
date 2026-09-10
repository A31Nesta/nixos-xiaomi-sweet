{
  networking.hostName = "surya";

  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";

  # Enable experimental Nix features (flakes).
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    trusted-users = ["@wheel"];
  };

  users = {
    mutableUsers = true;

    users.schphe = {
      isNormalUser = true;
      # Default password. Change it with `passwd`.
      initialPassword = "1234";
      extraGroups = ["wheel" "networkmanager"];
    };
  };

  # Enable SSH for deployment.
  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
  };

  security.sudo.wheelNeedsPassword = false;

  services.getty.autologinUser = "schphe";

  networking = {
    networkmanager.enable = true;
    firewall.enable = false;
  };

  system.stateVersion = "25.11";
}
