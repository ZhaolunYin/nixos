{ inputs, ... }:
{
    flake.nixosConfigurations.rpi = inputs.nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
            (inputs.import-tree ./.)
            (inputs.import-tree ../share)
            inputs.home-manager.nixosModules.home-manager
            inputs.nur.modules.nixos.default
            {
                home-manager = {
                    useGlobalPkgs = true;
                    useUserPackages = true;
                    users.admin = {
                        imports = [
                            inputs.catppuccin.homeModules.catppuccin
                            (inputs.import-tree ../share/_home)
                        ];
                        home.stateVersion = "26.05";
                    };
                    backupFileExtension = "hm-backup";
                };
            }
        ];
    };
}