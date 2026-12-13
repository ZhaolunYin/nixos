{ inputs, ... }:
{
    flake.nixosConfigurations.projector = inputs.nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
            (inputs.import-tree ./.)
            (inputs.import-tree ../share)
            inputs.disko.nixosModules.disko
            inputs.home-manager.nixosModules.home-manager
            inputs.nur.modules.nixos.default
            {
                home-manager = {
                    useGlobalPkgs = true;
                    useUserPackages = true;
                    users.projector = {
                        imports = [
                            inputs.catppuccin.homeModules.catppuccin
                            inputs.plasma-manager.homeModules.plasma-manager
                            (inputs.import-tree ./modules/_home)
                            (inputs.import-tree ../share/_home)
                            (inputs.import-tree ../share/_gui/_home)
                        ];
                        home.stateVersion = "26.05";
                    };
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