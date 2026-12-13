{ inputs, ... }:
{
    flake.nixosConfigurations.vm = inputs.nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
            (inputs.import-tree ./.)
            (inputs.import-tree ../share)
            inputs.disko.nixosModules.disko
            inputs.nur.modules.nixos.default
            inputs.home-manager.nixosModules.home-manager
            {
                home-manager = {
                    useGlobalPkgs = true;
                    useUserPackages = true;
                    users.zhaolun = {
                        imports = [
                            inputs.catppuccin.homeModules.catppuccin
                            inputs.nixvim.homeModules.nixvim
                            inputs.minesweeper.homeModules.default
                            (inputs.import-tree ../share/_home)
                            (inputs.import-tree ../share/_coding/_home)
                        ];
                        home.stateVersion = "26.05";
                    };
                    backupFileExtension = "hm-backup";
                };
            }
        ];
    };
}