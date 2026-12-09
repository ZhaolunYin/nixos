{ lib, ... }:
{
    services.homepage-dashboard = {
        enable = true;
        listenPort = 2000;
        services = [
            {
                AI = [
                    {
                        OpenWebUI = {
                            href = "http://192.168.1.11:2003";
                            description = "Local Chat interface";
                        };
                    }
                    {
                        SearXNG = {
                            href = "http://192.168.1.11:2002";
                            description = "SearXNG search";
                        };
                    }
                ];
                Development = [
                    {
                        Basalt = {
                            href = "http://192.168.1.11:2001";
                            description = "Local AI models";
                        };
                    }
                ];
            }
        ];
    };
    systemd.services.homepage-dashboard.environment = {
        HOMEPAGE_ALLOWED_HOSTS = lib.mkForce "*";
    };
}
