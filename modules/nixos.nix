{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.unity-via-distrobox;
in
{
  options.services.unity-via-distrobox.enable = lib.mkEnableOption "Unity development tools via Distrobox (system dependencies)";

  config = lib.mkIf cfg.enable {
    virtualisation.podman.enable = true;
    # Rootless podman needs FUSE for container mounts.
    programs.fuse.userAllowOther = true;
    environment.systemPackages = [
      pkgs.distrobox
      pkgs.podman
    ];
  };
}
