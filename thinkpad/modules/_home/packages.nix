{ pkgs, ... }:
{
    home.packages = with pkgs; [
        bambu-studio
        ddcutil
        gdb
        hugo
        llama-cpp-vulkan
        moonlight-qt
        noto-fonts-cjk-sans
        noto-fonts-color-emoji
        papirus-icon-theme
        pass
        pinentry-curses
        proton-vpn
        pssh
        python3
        qbittorrent
        otpclient
        sillytavern
        supertuxkart
        tor-browser
        wl-clip-persist
        valgrind
    ];
}
