{ pkgs, ... }:

{
    nixpkgs.config.allowUnfree = true;

    programs.firefox.enable = true;
    programs.nix-ld = {
        enable = true;
        libraries = with pkgs; [
            stdenv.cc.cc.lib
            zlib
        ];
    };
    programs.steam.enable = true;
    programs.virt-manager.enable = true;
    programs.zsh.enable = true;  

    services.upower.enable = true;
    services.fwupd.enable = true;
    services.openssh.enable = true;

    security.polkit.enable = true;

    documentation.dev.enable = true;

# List packages installed in system profile.
    # You can use https://search.nixos.org/ to find more packages (and options).
    environment.systemPackages = with pkgs; [
        brightnessctl
        cargo
        fzf
        gcc
        git
        gnumake
        jq
        libnotify
        man-pages
        man-pages-posix
        pkg-config
        qemu
        rustc
        tmux
        unzip
        wakeonlan
        wget
        wl-clipboard
        zip
    ];
}

