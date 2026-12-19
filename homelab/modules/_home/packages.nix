{ pkgs, ... }:
{
    programs.steam.enable = true;
    home.packages = with pkgs; [
        gcc
        pass
        python3
    ];
}
