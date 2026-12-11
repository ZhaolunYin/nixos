{ pkgs, ... }:
{
    programs.zsh.enable = true;
    users.mutableUsers = false;
    security.sudo.extraRules = [
        {
            users = [ "lab" ];
            commands = [
                {
                    command = "ALL";
                    options = [ "NOPASSWD" ];
                }
            ];
        }
    ];

    services.displayManager.autoLogin = {
        enable = true;
        user = "yxk";
    };

    users.users.lab = {
        isNormalUser = true;
        extraGroups = [ "wheel" "networkmanager" "libvirtd" "docker" ];
        hashedPassword = "$y$j9T$Cur1cOb.2uQWpyl4zQrYZ/$28ebqpkeYmFAI4eHXDIkmt/gNnvIzTyYIJUbdCqIYq6";
        packages = with pkgs; [
            gcc
            pass
            python3
        ];
    };
    users.users.yxk = {
        isNormalUser = true;
        extraGroups = [ "networkmanager" "libvirtd" ];
        hashedPassword = "$6$Dt.CpimXXd3AOKWS$ptEUS2z4TZp8IZjbA1GYF7XBdMb3I0Kx2wugi.6o4VGenV565TrTAK.DmdcdWDnR6rVh6Htl60E.n3ITCkMgU/";
        packages = with pkgs; [
            btop
            firefox
            remmina
        ];
    };
    users.users.root.hashedPassword = "!"; 
}
