{ inputs, ... }:
{
    flake.nixosConfigurations.thinkpad = inputs.nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
            (inputs.import-tree ./.)
            (inputs.import-tree ../share)
            (inputs.import-tree ../share/_hyprland)
            inputs.disko.nixosModules.disko
            inputs.home-manager.nixosModules.home-manager
            inputs.impermanence.nixosModules.impermanence
            inputs.nix-flatpak.nixosModules.nix-flatpak
            inputs.nur.modules.nixos.default
            {
                home-manager = {
                    useGlobalPkgs = true;
                    useUserPackages = true;
                    extraSpecialArgs = {
                        inherit (inputs) llm-agents;
                    };
                    users.zhaolun = {
                        imports = [
                            inputs.catppuccin.homeModules.catppuccin
                            inputs.noctalia.homeModules.default
                            inputs.nixvim.homeModules.nixvim
                            inputs.minesweeper.homeModules.default
                            (inputs.import-tree ./modules/_home)
                            (inputs.import-tree ../share/_home)
                            (inputs.import-tree ../share/_coding/_home)
                            (inputs.import-tree ../share/_gui/_home)
                            (inputs.import-tree ../share/_hyprland/_home)
                        ];
                        home.stateVersion = "26.05";
                    };
                    backupFileExtension = "hm-backup";
                };
            }
        ];
    };
}