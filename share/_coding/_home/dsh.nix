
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

  # Machine-wide Cordis patch.
  # Applies to every profile.
  # NOTE: a patch entry's config REPLACES the whole config of the target
  # entry, so this patch must carry every llm-pi-ai setting (providers AND
  # defaults). Per-profile patches cannot add keys on top of this one.
  cordisPatch = [
    {
      id = "llm-pi-ai";
      config = {
        defaultProvider = "basalt";
        defaultModel = "Qwen4-35B-A3B";
        providers.basalt = basaltProvider;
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

  # Profile manifests.
  # `dsh web` requires the web-app bundle on top of dsh-base; without it the
  # profile boots but nothing serves the UI (silent hang). These tuples must
  # match the shipped PROFILE_TEMPLATES in @deepseek-ai/dsh-official-bundles.
  webPackage = {
    name = "homelab-dsh-web";
    version = "1.0.0";
    private = true;
    dsh.profile.bundles = [
      "@deepseek-ai/dsh-base"
      "@deepseek-ai/dsh-web-app"
    ];
  };

  tuiPackage = {
    name = "homelab-dsh-tui";
    version = "1.0.0";
    private = true;
    dsh.profile.bundles = [
      "@deepseek-ai/dsh-base"
    ];
    dependencies = {
      "@dsh-tui/dsh-tui" = "latest";
    };
  };

in
{
  home.packages = with pkgs; [
    deepseek-harness
    nodejs
    chromium
  ];

  home.file = {
    # Global configuration.
    ".dsh/cordis.patch.yml".source =
      ymlFormat.generate "dsh-cordis-patch.yml" cordisPatch;

    ".dsh/.env".source = dshEnv;

    # Web profile.
    ".dsh/profiles/web/package.json".text =
      builtins.toJSON webPackage;

    # TUI profile.
    ".dsh/profiles/tui/package.json".text =
      builtins.toJSON tuiPackage;
  };
}
