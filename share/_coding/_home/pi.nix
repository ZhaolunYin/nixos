{ pkgs, ... }:
let
    jsonFormat = pkgs.formats.json { };

    settings = {
        defaultThinkingLevel = "high";
        packages = [
            # Interface
            "npm:pi-token-speed"
            "npm:pi-tool-display"
            # Planning and interaction
            "npm:@juicesharp/rpiv-ask-user-question"
            "npm:@juicesharp/rpiv-todo"
            "npm:@narumitw/pi-plan-mode"
            "npm:@narumitw/pi-btw"
            "npm:@narumitw/pi-progress"
            "npm:@sting8k/pi-vcc"
            # Multi-agent
            "npm:pi-subagents"
            "npm:pi-interactive-shell"
            # Code intelligence
            "npm:@harms-haus/pi-lens"
            "npm:@nicknisi/pi-ast-grep"
            # Research
            "npm:pi-searxng"
        ];
    };

    # `input` defaults to [ "text" ]; only list "image" for models whose Basalt
    # entry sets vision = "dynamic" in
    # homelab/modules/nixos/services/basalt.nix (see /v1/models for the served
    # input_modalities). Each contextWindow mirrors that model's max-context.
    models = {
        providers.basalt = {
            baseUrl = "http://192.168.1.11:2001/v1";
            api = "openai-completions";
            apiKey = "dummy";
            models = [
                {
                    id = "Qwen4-35B-A3B";
                    name = "Qwen4 35B A3B";
                    contextWindow = 262144;
                    input = [ "text" "image" ];
                }
                {
                    id = "mistral-5-nano";
                    name = "Mistral 5 Nano";
                    contextWindow = 1048576;
                }
                {
                    id = "muse-glimmer-1.5-30b";
                    name = "Muse Glimmer 1.5 30B";
                    contextWindow = 131072;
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
                {
                    id = "deepseek-v4.1-flash-1214";
                    name = "DeepSeek V4.1 Flash 1214";
                    contextWindow = 1048576;
                }
            ];
        };
    };

    searxng = {
        searxngUrl = "http://192.168.1.11:2002";
        timeoutMs = 30000;
        maxResults = 10;
    };

    mcp = {
        mcpServers.playwright = {
            command = "npx";
            args = [
                "-y" "@playwright/mcp@latest"
                "--executable-path" "${pkgs.chromium}/bin/chromium"
                "--isolated"
                "--no-sandbox"
            ];
        };
    };
in
{
    home.packages = with pkgs; [
        pi-coding-agent
        nodejs
    ];

    home.file = {
        ".pi/agent/settings.json".source = jsonFormat.generate "pi-settings.json" settings;
        ".pi/agent/models.json".source = jsonFormat.generate "pi-models.json" models;
        ".pi/searxng.json".source = jsonFormat.generate "pi-searxng.json" searxng;
        ".pi/agent/mcp.json".source = jsonFormat.generate "pi-mcp.json" mcp;
    };
}
