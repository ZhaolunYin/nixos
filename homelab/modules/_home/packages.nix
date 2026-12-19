{ pkgs, ... }:
{
    home.packages = with pkgs; [
        gcc
        pass
        python3
    ];
}
