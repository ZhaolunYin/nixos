{ config, pkgs, ... }:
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
        user = "lab";
    };

    users.users.lab = {
        isNormalUser = true;
        # video/render: DRM card + render node access for the autologin
        # Plasma/KWin session that Sunshine captures (matches yxk).
        extraGroups = [ "wheel" "networkmanager" "libvirtd" "video" "render" /*"procview"*/ "uinput" "input" ];
        hashedPassword = "$y$j9T$Cur1cOb.2uQWpyl4zQrYZ/$28ebqpkeYmFAI4eHXDIkmt/gNnvIzTyYIJUbdCqIYq6";
        packages = with pkgs; [
            gcc
            pass
            python3
        ];
    };
    users.users.yxk = {
        isNormalUser = true;
        # video/render: /dev/dri access for Sunshine KMS capture
        extraGroups = [ "networkmanager" "libvirtd" "video" "render" ];
        hashedPassword = "$6$Dt.CpimXXd3AOKWS$ptEUS2z4TZp8IZjbA1GYF7XBdMb3I0Kx2wugi.6o4VGenV565TrTAK.DmdcdWDnR6rVh6Htl60E.n3ITCkMgU/";
        packages = with pkgs; [
            btop
            firefox
            remmina
        ];
    };
    users.users.root.hashedPassword = "!"; 

    /*
    users.groups.procview.gid = 900;  # any unused GID

    boot.specialFileSystems."/proc".options = [
        "hidepid=invisible"
        "gid=${toString config.users.groups.procview.gid}"
    ];

    # these services need to see other users' processes
    systemd.services.systemd-logind.serviceConfig.SupplementaryGroups = [ "procview" ];
    systemd.services.polkit.serviceConfig.SupplementaryGroups = [ "procview" ];
    */
}
