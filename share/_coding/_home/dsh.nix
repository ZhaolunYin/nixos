{ pkgs, ... }:
let
    ymlFormat = pkgs.formats.yaml { };

    # Machine-wide Cordis patch: applies to every profile ($DSH_HOME/cordis.patch.yml).
    # See dsh docs/user/guide/providers.md and docs/user/guide/mcp-memory.md.
    cordisPatch = [
        # Model provider: same models as pi.nix
        {
            id = "llm-pi-ai";
            config = {
                providers.basalt = {
                    displayName = "basalt";
                    api = "openai-completions";
                    baseURL = "http://192.168.1.11:2001/v1";
                    apiKeyEnv = "BASALT_API_KEY";
                    # Mirrors pi.nix defaultThinkingLevel = "high"
                    reasoning = "high";
                    models = [
                        {
                            id = "Qwen4-35B-A3B";
                            name = "Qwen4 35B A3B";
                            contextWindow = 262144;
                            input = [ "text" "image" ];
                        }
                        {
                            id = "qwen4-35B-A3B-MXFP8";
                            name = "Qwen4 35B A3B MXFP8";
                            contextWindow = 262144;
                            input = [ "text" "image" ];
                        }
                        {
                            id = "qwen3.8-flash-next";
                            name = "Qwen3.8 Flash Next";
                            contextWindow = 131072;
                        }
                        {
                            id = "qwen4-35B-a3b-uncensored";
                            name = "Qwen4 35B A3B Uncensored";
                            contextWindow = 262144;
                            input = [ "text" "image" ];
                        }
                    ];
                };
            };
        }
        # MCP servers
        {
            insert = [
                {
                    id = "mcp-playwright";
                    name = "@deepseek-ai/dsh-mcp-client";
                    config = {
                        serverName = "playwright";
                        transport = "stdio";
                        command = "npx";
                        args = [
                            "-y"
                            "@playwright/mcp@latest"
                            "--executable-path"
                            "${pkgs.chromium}/bin/chromium"
                            "--isolated"
                            "--no-sandbox"
                        ];
                    };
                }
            ];
        }
    ];

    # Credential fallback layer ($DSH_HOME/.env), so BASALT_API_KEY resolves
    # without exporting it in the launching shell.
    dshEnv = pkgs.writeText "dsh-env" ''
        BASALT_API_KEY=***
    '';
in
{
    home.packages = with pkgs; [
        deepseek-harness
        nodejs
    ];

    home.file = {
        ".dsh/cordis.patch.yml".source = ymlFormat.generate "dsh-cordis-patch.yml" cordisPatch;
        ".dsh/.env".source = dshEnv;
    };
}