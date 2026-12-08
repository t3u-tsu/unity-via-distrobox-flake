{
  nixpkgs,
  home-manager,
  system ? "x86_64-linux",
}:

let
  mkConfig =
    {
      stopOnExit ? false,
      minimizeToTray ? false,
    }:
    home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.${system};
      modules = [
        ../modules/unity.nix
        {
          my.unity = {
            enable = true;
            inherit stopOnExit minimizeToTray;
          };
        }
        {
          home = {
            username = "test";
            homeDirectory = "/tmp/unity-test";
            stateVersion = "26.11";
          };
        }
      ];
    };
in
{
  default = mkConfig { };
  stopOnExit = mkConfig { stopOnExit = true; };
  minimizeToTray = mkConfig { minimizeToTray = true; };
  nixos = nixpkgs.lib.nixosSystem {
    inherit system;
    modules = [
      ../modules/nixos.nix
      {
        services.unity-via-distrobox.enable = true;
        system.stateVersion = "26.11";
      }
    ];
  };
}
