{ pkgs, ... }:
{
    programs.opencode = {
        enable = true;

        settings = {
            model = "basalt/Qwen4-35B-A3B";

            plugins = [
                {
                    package = "opencode-plugin-searxng";
                    options.url = "http://192.168.1.11:2002";
                }
            ];
            websearch.provider = "searxng";

            provider.basalt = {
                npm = "@ai-sdk/openai-compatible";
                name = "basalt (local)";
                options = {
                    baseURL = "http://192.168.1.11:2001/v1";
                    apiKey = "dummy";
                };
                models = {
                    "Qwen4-35B-A3B" = {
                        name = "Qwen4 35B A3B";
                        attachment = true;
                        limit = {
                            context = 262144;
                            output = 32768;
                        };
                    };
                    "qwen3.8-flash-next" = {
                        name = "Qwen3.8 Flash Next";
                        limit = {
                            context = 131072;
                            output = 32768;
                        };
                    };
                    "qwen4-35B-a3b-uncensored" = {
                        name = "Qwen4 35B A3B Uncensored";
                        attachment = true;
                        limit = {
                            context = 262144;
                            output = 32768;
                        };
                    };
                };
            };

            mcp.playwright = {
                type = "local";
                command = [
                    "npx"
                    "-y"
                    "@playwright/mcp@latest"
                    "--executable-path"
                    "${pkgs.chromium}/bin/chromium"
                    "--isolated"
                    "--no-sandbox"
                ];
                enabled = true;
            };

            # Kali Linux MCP server running on the homelab docker host
            # (homelab/modules/nixos/services/kali.nix).
            mcp.kali = {
                type = "remote";
                url = "http://192.168.1.11:2004/mcp";
                enabled = true;
            };
        };
    };
    home.packages = with pkgs; [ nodejs ];
}
