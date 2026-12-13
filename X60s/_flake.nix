{ inputs, ... }:
{
    flake.nixosConfigurations.X60s = inputs.nixpkgs-23_11.lib.nixosSystem {
        system = "i686-linux";
        specialArgs = {
            inherit inputs;
        };
        modules = [
            (inputs.import-tree ./.)
            inputs.home-manager-23_11.nixosModules.home-manager
            {
                home-manager = {
                    useGlobalPkgs = true;
                    useUserPackages = true;
                    extraSpecialArgs = {
                        inherit inputs;
                    };
                    users.zhaolun = {
                        imports = [
                            inputs.nixvim-23_11.homeManagerModules.nixvim
                            (inputs.import-tree ./modules/_home)
                        ];
                    };
                };
            }
        ];
    };
}