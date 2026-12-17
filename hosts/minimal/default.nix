{
  # V1d3t <=> A31^-1 dt <=> t/A31 => (valid chars only) t-a31
  networking.hostName = "t-a31";

  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";

  # Enable experimental Nix features (flakes).
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    trusted-users = ["@wheel"];
  };

  users = {
    mutableUsers = true;

    users.a31nesta = {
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

  networking = {
    networkmanager.enable = true;
    firewall.enable = false;
  };

  system.stateVersion = "26.11";
}
