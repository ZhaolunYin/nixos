# vim: set tabstop=4 shiftwidth=4 expandtab :
# Basalt (github.com/jesdga95/basalt): a local inference engine for NVIDIA Blackwell, serving the
# OpenAI and Anthropic APIs. It takes over port 2001 from services/llama.nix and serves the same
# model ids, so openclaw.nix and share/_coding/_home/pi.nix keep pointing at the same place.
#
# It runs as the container upstream's Dockerfile describes, built here with podman: the CUDA
# toolchain, the python venv and the compiled engine all live in the image, and nothing CUDA-related
# is in the Nix build.
#
# ── What is in this file ──────────────────────────────────────────────────────
# systemd.services.basalt-image  `podman build` of the flake's basalt source, once per source
# virtualisation.oci-containers  the container: the image above, the packs read-only on /models,
#                                the config on /data/basalt_config.json, the GPU through CDI
# basalt-pull-models             downloads the two .basalt packs into /var/lib/basalt/models
#
# ── First run ─────────────────────────────────────────────────────────────────
# 1. sudo basalt-pull-models          # 32 GiB + 122 GiB; needs ~160 GiB free in /var
# 2. nixos-rebuild switch --flake .#homelab
#    # the switch builds the image: a CUDA compile, ten to twenty minutes the first time
# 3. journalctl -u podman-basalt -f   # and -u basalt-image for the build itself
#
# The container waits for the packs: ConditionPathExists leaves it inactive instead of failing on
# missing weights and restarting until someone notices.
{
    pkgs,
    lib,
    basalt,
    ...
}:
let
    # Where the packs live, and what the container keeps beside them (per-model cache, engine log,
    # request totals): /var/lib/basalt is the container's /data, and HOME points there.
    stateDir = "/var/lib/basalt";
    modelsDir = "${stateDir}/models";

    # The packs the config below names, and what basalt-pull-models fetches. NVFP4 experts for both.
    packs = [
        {
            repo = "jesdga/Qwen4-35B-A3B-Basalt";
            file = "Qwen4-35B-A3B-NVFP4.basalt";
            alias = "Qwen4-35B-A3B";
            context = 196608;
        }
        {
            repo = "jesdga/Qwen3.8-Flash-Next-Basalt";
            file = "Qwen3.8-FN-NVFP4-DQ6_K.basalt";
            alias = "qwen3.8-flash-next";
            context = 131072;
        }
    ];

    containerService = "podman-basalt";
    imageBuildService = "basalt-image";

    # Tagged after the source, so updating the flake input rebuilds the image and an unchanged
    # source is a no-op instead of another ten-minute compile on every switch.
    imageTag =
        "localhost/basalt:0.7.0-${builtins.substring 0 12 (builtins.hashString "sha256" "${basalt}")}";

    # basalt_config.json, version 2 (docs/configuration/index.md upstream). Paths are the
    # container's: the packs are mounted on /models, and /data is writable (HOME lands there).
    #
    # Contexts and `kv int8` are what services/llama.nix ran on this card; `gpu "0"` is the only
    # card, and CDI shows the container just that one. Both packs are far larger than the 12 GiB of
    # VRAM, so the engine splits them itself: experts it cannot hold go to page-locked RAM and to
    # the SSD (the resident tier, the expert cache and the pool sizes are automatic, and only need
    # naming if a measured run says otherwise). Sampling is left to the packs: their
    # generation_config is temperature 1.0, top-p 0.95, top-k 20, which is what llama.nix set.
    serverConfig = builtins.toJSON {
        version = 2;
        models = map (
            p: {
                # the ids openclaw.nix and pi ask for; a request without a model is a 404 while two
                # are configured, so the names have to be exact.
                alias = p.alias;
                model = "/models/${p.file}";
                gpu = "0";
                kv = "int8";
                "max-context" = p.context;
            }
        ) packs;
        engine = {
            # services.llama-cpp's sleep-idle-seconds: the engine sleeps after an idle hour and
            # wakes on the next request. Shared by both models, so one sleep for the pair.
            "idle-sleep" = 3600;
        };
        server = {
            host = "0.0.0.0"; # the LAN reaches it, as with llama.cpp: no api-key
            port = 2001; # the image's ENTRYPOINT does not override it, so the port map has to match
            # /data, not ${stateDir}: the server writes it inside the container.
            "totals-file" = "/data/totals.json";
        };
    };

    configFile = pkgs.writeText "basalt_config.json" serverConfig;

    # The packs are 155 GiB and never go into the Nix store or the image. Resumable, and re-running
    # it is the check: hf download skips files that are already there and whole.
    pullModels = pkgs.writeShellScriptBin "basalt-pull-models" ''
        set -euo pipefail
        mkdir -p ${modelsDir}
    ${lib.concatMapStringsSep "\n" (p: ''
        echo "== ${p.repo} / ${p.file}"
        ${pkgs.python3Packages.huggingface-hub}/bin/hf download ${p.repo} ${p.file} --local-dir ${modelsDir}
    '') packs}
    '';
in
{
    # Rootful: the packs, the NVIDIA device nodes and the image storage are all root-owned, and the
    # container mounts /var/lib/basalt the same way services.llama-cpp used /var/lib.
    virtualisation.podman.enable = true;

    # Generates /run/cdi/nvidia.yaml at boot, which is what makes `nvidia.com/gpu=all` below
    # resolvable. Without it the container starts and finds no GPU.
    hardware.nvidia-container-toolkit.enable = true;

    virtualisation.oci-containers = {
        backend = "podman";
        containers.basalt = {
            image = imageTag;
            pull = "never"; # built by basalt-image.service, not in a registry
            autoStart = true;

            volumes = [
                "${stateDir}:/data"
                "${modelsDir}:/models"
                # the image's entrypoint is `basalt serve --config /data/basalt_config.json`
                "${configFile}:/data/basalt_config.json:ro"
            ];
            ports = [ "2001:2001" ];

            devices = [ "nvidia.com/gpu=all" ];
            capabilities = {
                # locking the resident expert tier past the 64 KiB default
                IPC_LOCK = true;
            };
            extraOptions = [
                "--ulimit"
                "memlock=-1:-1"
            ];
        };
    };

    systemd.services.${imageBuildService} = {
        description = "Build the basalt container image";
        documentation = [ "https://github.com/jesdga95/basalt" ];
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        before = [ "${containerService}.service" ];

        path = [ pkgs.podman ];
        serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
        };

        script = ''
            if ${pkgs.podman}/bin/podman image exists ${lib.escapeShellArg imageTag}; then
                echo "image ${imageTag} is already built"
                exit 0
            fi

            # -DBASALT_MODELS is required and an unknown id stops the build. Both served models are
            # the qwen4exp architecture (Qwen4-35B-A3B and Qwen3.8-Flash-Next share it), so the
            # other architectures are left out -- that is most of the compile. The Dockerfile
            # compiles for sm_120, the RTX 5070, and needs no GPU to do it.
            exec ${pkgs.podman}/bin/podman build \
                --build-arg BASALT_MODELS=qwen4exp \
                --tag ${lib.escapeShellArg imageTag} \
                ${basalt}
        '';
    };

    systemd.services.${containerService} = {
        after = [
            "${imageBuildService}.service"
            "nvidia-container-toolkit-cdi-generator.service"
        ];
        requires = [
            "${imageBuildService}.service"
            "nvidia-container-toolkit-cdi-generator.service"
        ];

        serviceConfig = {
            # /data and the packs have to exist before the mounts are set up.
            StateDirectory = "basalt";

            # No pack, no start: the unit stays inactive rather than failing and restarting on a
            # missing 155 GiB of weights.
            ConditionPathExists = map (p: "${modelsDir}/${p.file}") packs;
        };
    };

    environment.systemPackages = [ pullModels ];
}