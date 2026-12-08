{
  description = "Unity Hub & Unity Editor on NixOS via Distrobox";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
      ];
    in
    {
      homeModules.unity = import ./modules/unity.nix;
      nixosModules.unity = import ./modules/nixos.nix;

      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          tests = import ./test/eval.nix { inherit nixpkgs home-manager system; };

          # Assert generated files, desktop entry, and activation are wired up.
          # `extra` adds variant-specific assertions; any failure fails the build.
          mkModuleEval =
            name: test: extra:
            let
              unityhubPkg = nixpkgs.lib.findFirst (
                p: p.name == "unityhub"
              ) (throw "unityhub package not found") test.config.home.packages;
              desktopPkg = nixpkgs.lib.findFirst (
                p: p.name == "unityhub.desktop"
              ) (throw "unityhub.desktop package not found") test.config.home.packages;
            in
            pkgs.runCommand "unity-module-eval-${name}" { } ''
              set -euo pipefail
              test -x "${unityhubPkg}/bin/unityhub"
              test -f "${test.config.xdg.configFile."unity-via-distrobox/distrobox.ini".source}"
              desktop="${desktopPkg}/share/applications/unityhub.desktop"
              test -f "$desktop"
              grep -q '^Exec=.*unityhub %U$' "$desktop"
              grep -q '^MimeType=.*x-scheme-handler/unityhub' "$desktop"
              grep -q '^StartupNotify=true$' "$desktop"
              grep -q '^Icon=unityhub$' "$desktop"
              grep -q '^Categories=Development' "$desktop"
              grep -q '^Terminal=false$' "$desktop"
              test -n "${test.config.home.activation.ensureMinimizeToTray.data}"
              ${extra}
              touch "$out"
            '';
        in
        {
          module-eval = mkModuleEval "default" tests.default "";
          module-eval-stop-on-exit = mkModuleEval "stop-on-exit" tests.stopOnExit ''
            unityhub="${
              nixpkgs.lib.findFirst (
                p: p.name == "unityhub"
              ) (throw "unityhub package not found") tests.stopOnExit.config.home.packages
            }/bin/unityhub"
            grep -q 'UNITY_STOP_ON_EXIT=true' "$unityhub"
          '';
          module-eval-minimize-to-tray = mkModuleEval "minimize-to-tray" tests.minimizeToTray ''
            echo "${tests.minimizeToTray.config.home.activation.ensureMinimizeToTray.data}" \
              | grep -q 'ensure-minimize-to-tray.ysh true'
          '';
          nixos-module-eval =
            let
              cfg = tests.nixos.config;
            in
            pkgs.runCommand "unity-nixos-module-eval" { } ''
              set -euo pipefail
              test "${nixpkgs.lib.boolToString cfg.virtualisation.podman.enable}" = "true"
              test "${nixpkgs.lib.boolToString cfg.programs.fuse.userAllowOther}" = "true"
              pkgs_list="${
                builtins.concatStringsSep "\n" (builtins.map (p: p.pname or p.name) cfg.environment.systemPackages)
              }"
              echo "$pkgs_list" | grep -q '^distrobox$'
              echo "$pkgs_list" | grep -q '^podman$'
              touch "$out"
            '';
          ysh-syntax = pkgs.runCommand "unity-ysh-syntax" { } ''
            ${pkgs.oils-for-unix}/bin/ysh -n ${./files/unityhub.ysh}
            ${pkgs.oils-for-unix}/bin/ysh -n ${./files/ensure-minimize-to-tray.ysh}
            touch $out
          '';
        }
      );

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
