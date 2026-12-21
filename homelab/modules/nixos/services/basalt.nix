{ pkgs, lib, ... }:
let
    jsonFormat = pkgs.formats.json { };

    # 1. Build Basalt C++/CUDA binaries and bundle serve/ + requirements.txt from GitHub
    basaltPkg = pkgs.cudaPackages_13.backendStdenv.mkDerivation {
        pname = "basalt";
        version = "0.10.0";

        src = pkgs.fetchFromGitHub {
            owner = "jesdga95";
            repo = "basalt";
            rev = "v0.10.0"; # Or a specific commit hash from main
            # On first nixos-rebuild, Nix will print the expected sha256; paste it here:
            hash = "sha256-53agA1fJClUF39AYfy4jUxFDfxe9W0bx58UAOTqqVv8=";
        };

        nativeBuildInputs = with pkgs; [
            cmake
            ninja
            python312
            makeWrapper
            uv
            cudaPackages_13.cuda_nvcc
        ];

        buildInputs = with pkgs; [
            cudaPackages_13.cudatoolkit
            cudaPackages_13.cuda_cudart
            cudaPackages_13.libcublas
        ];

        cmakeFlags = [
            "-DCMAKE_BUILD_TYPE=Release"
            "-DBASALT_MODELS=all"
            "-DBASALT_PYTHON_ENV=OFF"
        ];

        # CMake outputs bin/basalt, bin/basalt-bench, bin/basalt-probe, bin/basalt-vision
        # Copy binaries plus serve/, data/, and requirements.txt into the Nix store output
        installPhase = ''
            runHook preInstall

            mkdir -p $out/bin $out/share/basalt
            cp -r ../bin/* $out/bin/

            cp -r ../serve ../data ../pyproject.toml ../uv.lock $out/
            cp -r ../serve ../data ../pyproject.toml ../uv.lock $out/share/basalt/

            [ -d ../scripts ] && cp -r ../scripts $out/ && cp -r ../scripts $out/share/basalt/
            [ -d ../tools ] && cp -r ../tools $out/ && cp -r ../tools $out/share/basalt/
            cp -f ../*.py $out/share/basalt/ 2>/dev/null || true

            # Wrap binaries so they find CUDA 13 and NVIDIA driver libraries at runtime
            for prog in $out/bin/*; do
                wrapProgram "$prog" \
                    --prefix LD_LIBRARY_PATH : "/run/opengl-driver/lib:${lib.makeLibraryPath [
                        pkgs.cudaPackages_13.cudatoolkit
                        pkgs.cudaPackages_13.cuda_cudart
                        pkgs.cudaPackages_13.libcublas
                    ]}"
            done

            runHook postInstall
        '';
    };

    # 2. Declarative basalt_config.json (Schema v2)
    basaltConfig = {
        version = 2;
        models = [
            {
                alias = "Qwen4-35B-A3B";
                model = "/var/lib/basalt/models/Qwen4-35B-A3B-NVFP4.basalt";
                gpu = "0";
                max-context = 262144;
                kv = "int8";
                vision = "dynamic";
                max-running = 4;
            }
            {
                alias = "mistral-5-nano";
                model = "/var/lib/basalt/models/Mistral-5-Nano-Preview-MXFP4.basalt";
                gpu = "0";
                max-context = 262144;
                kv = "int8";
                max-running = 2;
            }
            {
                alias = "muse-glimmer-1.5-30b-stq";
                model = "/var/lib/basalt/models/Muse-Glimmer-1.5-30B-STQ-2.50bpw-Attn3.00.basalt";
                gpu = "0";
                # >= 65536 as asked. On the 12 GB card, weights (9.0 GiB) + DFlash 2
                # drafter (1.74 GiB) + int8 KV leave room for 64K context; 128K+ with
                # the drafter is the 16 GB tier per the pack's guide.
                max-context = 65536;
                # int8 keeps STQ fidelity (the guide recommends it over nvfp4)
                kv = "int8";
                # museglimmer supports only `dynamic` vision: the ViT-G/14 tower stays
                # in pinned host RAM and streams two layers at a time (0 GiB idle
                # VRAM) -- the CPU-side vision behaviour this model allows.
                vision = "dynamic";
                # Meta's DFlash 2 drafter bundled in the STQ pack
                drafter = "dflash2";
                spec = 16;
                # default 1 GiB; lowered so weights + drafter + 64K KV fit the 12 GB card
                vram-reserve-mib = 300;
                max-running = 2;
            }
            {
                alias = "qwen3.8-flash-next";
                model = "/var/lib/basalt/models/Qwen3.8-FN-NVFP4-DQ6_K.basalt";
                gpu = "0";
                max-context = 131072;
                kv = "nvfp4";
                max-running = 1;
            }
            {
                alias = "qwen4-35B-a3b-uncensored";
                model = "/var/lib/basalt/models/Qwen4-35B-A3B-abliterated-MXFP8.basalt";
                gpu = "0";
                max-context = 262144;
                kv = "int8";
                vision = "dynamic";
                max-running = 2;
            }
            {
                alias = "deepseek-v4.1-flash-1214";
                model = "/var/lib/basalt/models/DeepSeek-V4.1-Flash-1214-UD-IQ1_M.basalt";
                gpu = "0";
                max-context = 131072;
                kv = "fp8";
                max-running = 1;
                spec = 0;
            }
        ];
        engine = {
            resident-experts = true;
            idle-unload = 300;
            idle-sleep = 600;
        };
        server = {
            host = "0.0.0.0";
            port = 2001;
            lazy = true;

            cost-in = 0.06;
            cost-out = 0.36;
            cost-cache-write = 0.075;
            cost-cache-hit = 0.003;
        };
    };
    configFile = jsonFormat.generate "basalt_config.json" basaltConfig;
in
{
    # Expose basalt, basalt-bench, basalt-probe, and basalt-vision system-wide
    environment.systemPackages = [
        basaltPkg
        pkgs.ffmpeg # Required if using --vision with video inputs
    ];

    # Dedicated system user and /var/lib/basalt state directory
    users.users.basalt = {
        isSystemUser = true;
        group = "basalt";
        home = "/var/lib/basalt";
        createHome = true;
    };
    users.groups.basalt = { };

    # 3. Bootstrap Python venv (requirements.txt) and download the .basalt model file
    systemd.services.basalt-setup = {
        description = "Install Basalt Python dependencies and download model weights";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        before = [ "basalt.service" ];
        wantedBy = [ "multi-user.target" ];

        path = with pkgs; [ python312 uv gcc stdenv.cc.cc.lib ];

        serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            User = "basalt";
            Group = "basalt";
            WorkingDirectory = "/var/lib/basalt";
            Environment = [
                "LD_LIBRARY_PATH=${pkgs.stdenv.cc.cc.lib}/lib"
                "UV_PROJECT_ENVIRONMENT=/var/lib/basalt/.venv"
                "UV_CACHE_DIR=/var/lib/basalt/.cache/uv"
                "UV_PYTHON=${pkgs.python312}/bin/python"
                "UV_PYTHON_DOWNLOADS=never"
            ];
            # hf token
            EnvironmentFile = "-/etc/basalt-env";
        };

        script = ''
            mkdir -p /var/lib/basalt/models /var/lib/basalt/.cache

            uv sync --locked --inexact --project ${basaltPkg}/share/basalt
            uv pip install --python /var/lib/basalt/.venv/bin/python huggingface_hub

            # Download the .basalt model files if not already present
            if [ ! -f /var/lib/basalt/models/Qwen3.8-FN-NVFP4-DQ6_K.basalt ]; then
                /var/lib/basalt/.venv/bin/hf download \
                    jesdga/Qwen3.8-Flash-Next-Basalt \
                    Qwen3.8-FN-NVFP4-DQ6_K.basalt \
                    --local-dir /var/lib/basalt/models
            fi
            if [ ! -f /var/lib/basalt/models/Qwen4-35B-A3B-NVFP4.basalt ]; then
                /var/lib/basalt/.venv/bin/hf download \
                    jesdga/Qwen4-35B-A3B-Basalt \
                    Qwen4-35B-A3B-NVFP4.basalt \
                    --local-dir /var/lib/basalt/models
            fi
            if [ ! -f /var/lib/basalt/models/Mistral-5-Nano-Preview-MXFP4.basalt ]; then
                /var/lib/basalt/.venv/bin/hf download \
                    jesdga/Mistral-5-Nano-Basalt \
                    Mistral-5-Nano-Preview-MXFP4.basalt \
                    --local-dir /var/lib/basalt/models
            fi
            if [ ! -f /var/lib/basalt/models/Muse-Glimmer-1.5-30B-STQ-2.50bpw-Attn3.00.basalt ]; then
                /var/lib/basalt/.venv/bin/hf download \
                    florian862-art/Muse-Glimmer-1.5-30B-STQ-Basalt \
                    Muse-Glimmer-1.5-30B-STQ-2.50bpw-Attn3.00.basalt \
                    --local-dir /var/lib/basalt/models
            fi
            if [ ! -f /var/lib/basalt/models/Qwen4-35B-A3B-abliterated-MXFP8.basalt ]; then
                /var/lib/basalt/.venv/bin/hf download \
                    SC117/Qwen4-35B-A3B-abliterated-Basalt \
                    Qwen4-35B-A3B-abliterated-MXFP8.basalt \
                    --local-dir /var/lib/basalt/models
            fi
            if [ ! -f /var/lib/basalt/models/DeepSeek-V4.1-Flash-1214-UD-IQ1_M.basalt ]; then
                /var/lib/basalt/.venv/bin/hf download \
                    jesdga/DeepSeek-V4.1-Flash-1214-Basalt \
                    DeepSeek-V4.1-Flash-1214-UD-IQ1_M.basalt \
                    --local-dir /var/lib/basalt/models
            fi
        '';
    };

    # 4. Run Basalt inference server using the built binary, venv Python, and v2 config
    systemd.services.basalt = {
        description = "Basalt AI Inference Server";
        after = [ "network.target" "basalt-setup.service" ];
        requires = [ "basalt-setup.service" ];
        wantedBy = [ "multi-user.target" ];

        environment = {
            PYTHONPATH = "${basaltPkg}/share/basalt:${basaltPkg}/share/basalt/scripts:${basaltPkg}/share/basalt/tools";
        };

        serviceConfig = {
            User = "basalt";
            Group = "basalt";
            # Run inside share/basalt so serve/ and data/ relative paths resolve cleanly
            WorkingDirectory = "${basaltPkg}/share/basalt";
            ExecStart = "${basaltPkg}/bin/basalt serve --config ${configFile} --python /var/lib/basalt/.venv/bin/python";
            Restart = "on-failure";
            RestartSec = 5;
            SupplementaryGroups = [ "video" "render" ];
        };
    };
}
