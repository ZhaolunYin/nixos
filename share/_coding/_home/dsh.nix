{ pkgs, ... }:

let
    ymlFormat = pkgs.formats.yaml { };

    # Shared Basalt provider configuration.
    basaltProvider = {
        displayName = "Basalt";
        api = "openai-completions";
        baseURL = "http://192.168.1.11:2001/v1";
        apiKeyEnv = "BASALT_API_KEY";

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

    # Machine-wide Cordis patch. Applies to every profile.
    # A patch entry's config REPLACES the whole config of the target entry.
    cordisPatch = [
        {
            id = "llm-pi-ai";
            config.providers.basalt = basaltProvider;
        }

        # The default model lives in its own entry, not under llm-pi-ai.
        {
            id = "agent-default-model";
            config = {
                provider = "basalt";
                model = "Qwen4-35B-A3B";
            };
        }

        {
            insert = [
                {
                    id = "mcp-playwright";
                    name = "@deepseek-ai/dsh-mcp-client";
                    config = {
                        serverName = "playwright";
                        transport = "stdio";
                        command = "${pkgs.nodejs}/bin/npx";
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

    # Shared environment.
    dshEnv = pkgs.writeText "dsh-env" ''
        BASALT_API_KEY=dummy
    '';

    # `dsh web` requires the web-app bundle on top of dsh-base.
    webPackage = {
        name = "homelab-dsh-web";
        version = "1.0.0";
        private = true;
        dsh.profile.bundles = [
            "@deepseek-ai/dsh-base"
            "@deepseek-ai/dsh-web-app"
        ];
    };

    # TUI profile plugins: list them here with exact versions. `dsh-tui`
    # installs, updates and removes them to match on its next start.
    # The first entry is the terminal UI itself (dsh has no built-in one).
    tuiPlugins = {
        "@deepseek-harness-tui/dsh-tui" = "0.20.2";
    };

    # dsh and pnpm manage profiles/tui themselves, so Nix must not write there.
    dshTui = pkgs.writeShellApplication {
        name = "dsh-tui";
        runtimeInputs = [ pkgs.deepseek-harness pkgs.jq ];
        text = ''
            manifest="''${DSH_HOME:-$HOME/.dsh}/profiles/tui/package.json"
            want=${pkgs.lib.escapeShellArg (builtins.toJSON tuiPlugins)}
            have=$(jq -cS '.dependencies // {}' "$manifest" 2>/dev/null || echo '{}')

            if [ "$have" != "$want" ]; then
                mapfile -t extra < <(jq -rn --argjson h "$have" --argjson w "$want" '($h | keys) - ($w | keys) | .[]')
                if [ "''${#extra[@]}" -gt 0 ]; then
                    dsh plugin --profile tui remove "''${extra[@]}"
                fi
                dsh plugin --profile tui add ${pkgs.lib.escapeShellArgs
                    (pkgs.lib.mapAttrsToList (name: version: "${name}@${version}") tuiPlugins)}
            fi

            exec dsh --profile tui "$@"
        '';
    };

in
{
    home.packages = with pkgs; [
        deepseek-harness
        dshTui
        nodejs
        chromium
    ];

    home.file = {
        # Global configuration.
        ".dsh/cordis.patch.yml".source =
            ymlFormat.generate "dsh-cordis-patch.yml" cordisPatch;

        ".dsh/profiles/profiles/tui/cordis.patch.yml".source =
            ymlFormat.generate "dsh-cordis-patch.yml" cordisPatch;

        ".dsh/.env".source = dshEnv;

        # Web profile.
        ".dsh/profiles/web/package.json".text =
            builtins.toJSON webPackage;
    };
}
