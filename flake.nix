{
    description = "My Nixos config";

    inputs = {
        # Not a flake: the source is the build input (homelab/modules/nixos/services/basalt.nix).
        basalt = {
            url = "github:jesdga95/basalt";
            flake = false;
        };
        catppuccin.url = "github:catppuccin/nix";
        disko.url = "github:nix-community/disko";
        flake-parts.url = "github:hercules-ci/flake-parts";
        home-manager.url = "github:nix-community/home-manager";
        home-manager-23_11 = {
            url = "github:nix-community/home-manager/release-23.11";
            inputs.nixpkgs.follows = "nixpkgs-23_11";
        };
        impermanence.url = "github:nix-community/impermanence";
        import-tree.url = "github:denful/import-tree";
        llama-cpp.url = "github:ggml-org/llama.cpp";
        llm-agents.url = "github:numtide/llm-agents.nix";
        minesweeper.url = "github:zhaolunyin/minesweeper-tui";
        nixpkgs.url = "nixpkgs/nixos-unstable";
        nixpkgs-23_11.url = "nixpkgs/nixos-23.11";
        nixvim.url = "github:nix-community/nixvim";
        nixvim-23_11 = {
            url = "github:nix-community/nixvim/nixos-23.11";
            inputs.nixpkgs.follows = "nixpkgs-23_11";
        };
        nix-flatpak.url = "github:gmodena/nix-flatpak";
        openclaw.url = "github:openclaw/nix-openclaw";
        nur.url = "github:nix-community/NUR";
        noctalia.url = "github:noctalia-dev/noctalia-shell";
        plasma-manager.url = "github:nix-community/plasma-manager";
    };

    outputs = inputs@{ flake-parts, ... }:
        flake-parts.lib.mkFlake { inherit inputs; } {
            imports = [
                ./X60s/_flake.nix
                ./homelab/_flake.nix
                ./projector/_flake.nix
                ./rpi/_flake.nix
                ./thinkpad/_flake.nix
                ./vm/_flake.nix
            ];
        };
}