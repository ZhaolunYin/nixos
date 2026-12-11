{
    networking.firewall = {
        allowedTCPPorts = [
            22 # ssh
            80 # caddy
            2000 # homepage
            2001 # basalt
            2002 # searxng
            2003 # open webui
            2004 # kali mcp

            5900 # qemu
            5901 # qemu
            5902 # qemu
            5903 # qemu

            # dev
            8000
            8080
        ];
    };
}
