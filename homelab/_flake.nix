{ inputs, ... }:
{
    flake.nixosConfigurations.homelab = inputs.nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
            inherit (inputs) llama-cpp openclaw;
            basalt = inputs.basalt;
        };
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
                    users.lab = {
                        imports = [
                            inputs.catppuccin.homeModules.catppuccin
                            inputs.nixvim.homeModules.nixvim
                            (inputs.import-tree ./modules/_home)
                            (inputs.import-tree ../share/_home)
                            (inputs.import-tree ../share/_coding/_home)
                            (inputs.import-tree ../share/_gui/_home)
                        ];
                        home.stateVersion = "26.05";
                    };
                    backupFileExtension = "hm-backup";
                };
            }
        ];
    };
}
