# vim: set tabstop=4 shiftwidth=4 expandtab :
# Basalt (github.com/jesdga95/basalt): a local inference engine for NVIDIA Blackwell, serving the
# OpenAI and Anthropic APIs. It takes over port 2001 from services/llama.nix and serves the same two
# model ids, so openclaw.nix and share/_coding/_home/pi.nix keep pointing at the same place.
#
# ── What is in this file ──────────────────────────────────────────────────────
# basaltPkg           the engine, compiled from the flake input for sm_120 (the RTX 5070) with the
#                     qwen4exp model pack only -- the architecture both served models run on
# systemd.services.basalt    `basalt serve --config <the generated basalt-config.json>`
# basalt-pull-models  downloads the two .basalt packs into /var/lib/basalt/models
#
# ── First run ─────────────────────────────────────────────────────────────────
# 1. sudo basalt-pull-models          # 32 GiB + 122 GiB; needs ~160 GiB free in /var
# 2. nixos-rebuild switch --flake .#homelab
# 3. journalctl -u basalt -f          # the first load of a pack takes a while
#
# The unit waits for the packs: ConditionPathExists leaves it inactive instead of failing on missing
# weights and restarting until someone notices.
{
    pkgs,
    lib,
    basalt,
    ...
}:
let
    inherit (pkgs) cudaPackages;

    # Where the packs live, and what the server keeps beside them (per-model cache, engine log,
    # request totals).
    stateDir = "/var/lib/basalt";
    modelsDir = "${stateDir}/models";

    # The packs the config below names, and what basalt-pull-models fetches. NVFP4 experts for both.
    packs = [
        {
            repo = "jesdga/Qwen4-35B-A3B-Basalt";
            file = "Qwen4-35B-A3B-NVFP4.basalt";
        }
        {
            repo = "jesdga/Qwen3.8-Flash-Next-Basalt";
            file = "Qwen3.8-FN-NVFP4-DQ6_K.basalt";
        }
    ];

    # The python the server runs on: serve/ and tools/ import these (requirements.txt).
    serverPython = pkgs.python3.withPackages (
        ps: with ps; [
            numpy
            jinja2
            markupsafe
            regex
            pyyaml
            tqdm
            pillow
            pypdf
            psutil
        ]
    );

    # cuBLAS is the one CUDA library the engine links at run time; libstdc++ comes from the toolchain.
    runtimeLibs = lib.makeLibraryPath [
        cudaPackages.cudatoolkit
        cudaPackages.libcublas
        pkgs.stdenv.cc.cc.lib
    ];

    basaltPkg = pkgs.stdenv.mkDerivation {
        pname = "basalt";
        version = "0.7.0"; # project(basalt VERSION ...) in CMakeLists.txt, the release tag
        src = basalt;

        nativeBuildInputs = [
            pkgs.cmake
            pkgs.makeWrapper
            cudaPackages.cuda_nvcc
        ];
        buildInputs = [
            cudaPackages.cudatoolkit
            cudaPackages.libcublas
        ];

        # Two things upstream does not expect on NixOS: it writes its executables into
        # <source root>/bin, and `src` is a read-only store path, so the tree is copied into the
        # build directory; and it has no install target, so installPhase lays out the tree by hand.
        dontConfigure = true;
        dontBuild = true;
        dontInstall = true;

        buildPhase = ''
            runHook preBuild

            cp -R ${basalt} src-tree
            chmod -R u+w src-tree

            # -DBASALT_MODELS is required and an unknown id stops the build. Both served models are
            # the qwen4exp architecture (Qwen4-35B-A3B and Qwen3.8-Flash-Next share it), so the
            # other eight architectures are left out -- that is most of the compile.
            cmake -S src-tree -B build -Wno-dev \
                -DCMAKE_BUILD_TYPE=Release \
                -DBASALT_MODELS=qwen4exp \
                -DCMAKE_CUDA_ARCHITECTURES=120 \
                -DCMAKE_CUDA_COMPILER=${cudaPackages.cuda_nvcc}/bin/nvcc \
                -DCUDAToolkit_ROOT=${cudaPackages.cudatoolkit}
            cmake --build build -j "''${NIX_BUILD_CORES:-1}"

            runHook postBuild
        '';

        installPhase = ''
            runHook preInstall

            # The install root is the directory above the executable (install_root(),
            # src/platform/file.cpp): the engine reads its expert profiles from <root>/data/profiles,
            # and `basalt serve` chdirs there and runs `python3 -m serve.server`. So the tree keeps
            # its own bin/ under lib/basalt, and $out/bin/basalt is a wrapper around the real binary.
            local root="$out/lib/basalt"
            mkdir -p "$root" "$out/bin"
            cp -R src-tree/bin "$root/bin"
            cp -R src-tree/serve src-tree/tools src-tree/data "$root/"
            install -Dm644 src-tree/LICENSE "$root/LICENSE"
            install -Dm644 src-tree/THIRD_PARTY_LICENSES "$root/THIRD_PARTY_LICENSES"

            # PATH: `basalt serve` runs the server as `python3 -m serve.server` and takes the first
            # python3 on PATH when <install root>/.venv does not exist (python_interpreter(),
            # src/platform/system.cpp). The wrapper supplies it, the engine never looks for a venv.
            for tool in basalt basalt-bench basalt-probe; do
                makeWrapper "$root/bin/$tool" "$out/bin/$tool" \
                    --prefix LD_LIBRARY_PATH : "${runtimeLibs}" \
                    --prefix PATH : "${serverPython}/bin"
            done

            runHook postInstall
        '';

        meta = with lib; {
            description = "Local inference engine for NVIDIA Blackwell GPUs";
            homepage = "https://github.com/jesdga95/basalt";
            license = licenses.mit;
            platforms = [ "x86_64-linux" ];
            mainProgram = "basalt";
            sourceProvenance = [ sourceTypes.fromSource ];
        };
    };

    # basalt_config.json, version 2 (docs/configuration/index.md upstream).
    #
    # Contexts and `kv int8` are what services/llama.nix ran on this card; `gpu "0"` is the only card.
    # Both packs are far larger than the 12 GiB of VRAM, so the engine splits them itself: experts it
    # cannot hold go to page-locked RAM and to the SSD (`resident`, `expert-cache` and the pool
    # settings are automatic, and only need naming if a measured run says otherwise).
    # Sampling is left to the packs: their generation_config is temperature 1.0, top-p 0.95, top-k 20,
    # which is what llama.nix set by hand.

    serverConfig = builtins.toJSON {
        version = 2;
        models = [
            {
                # the ids openclaw.nix and pi ask for; a request without a model is a 404 while two
                # are configured, so the names have to be exact.
                alias = "Qwen4-35B-A3B";
                model = "${modelsDir}/Qwen4-35B-A3B-NVFP4.basalt";
                gpu = "0";
                kv = "int8";
                "max-context" = 196608;
            }
            {
                alias = "qwen3.8-flash-next";
                model = "${modelsDir}/Qwen3.8-FN-NVFP4-DQ6_K.basalt";
                gpu = "0";
                kv = "int8";
                "max-context" = 131072;
            }
        ];
        engine = {
            # services.llama-cpp's sleep-idle-seconds: an engine sleeps after an idle hour and wakes
            # on the next request. Shared by both models, so one sleep for the pair.
            "idle-sleep" = 3600;
        };
        server = {
            host = "0.0.0.0"; # the LAN reaches it, as with llama.cpp: no api-key
            port = 2001;
            # next to the config by default, and /etc/basalt is read-only
            "totals-file" = "${stateDir}/totals.json";
        };
    };

    configFile = pkgs.writeText "basalt-config.json" serverConfig;

    # The packs are 155 GiB and never go into the Nix store. Resumable, and re-running it is the
    # check: hf download skips files that are already there and whole.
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
    systemd.services.basalt = {
        description = "Basalt inference server";
        documentation = [ "https://github.com/jesdga95/basalt" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];

        serviceConfig = {
            ExecStart = "${basaltPkg}/bin/basalt serve --config ${configFile}";
            Restart = "on-failure";
            RestartSec = 15;

            # The resident expert tier is page-locked and the packs are mmap'd; systemd's 64 MiB
            # memlock default would refuse the load.
            LimitMEMLOCK = "infinity";

            # The server keeps its per-model cache and engine log under $HOME/.cache/basalt, and the
            # packs are downloaded into ${modelsDir} by hand.
            Environment = [
                "HOME=${stateDir}"
                "PYTHONUNBUFFERED=1"
            ];
            StateDirectory = "basalt";

            # No pack, no start: the unit stays inactive rather than failing and restarting on a
            # missing 155 GiB of weights.
            ConditionPathExists = map (p: "${modelsDir}/${p.file}") packs;

            # Runs as root, as services.llama-cpp did: the packs and the NVIDIA device nodes are
            # root-owned. For an unprivileged user, add User/Group here and give that user the GPU
            # nodes and read access to ${modelsDir}.
        };
    };

    environment.systemPackages = [
        basaltPkg
        pullModels
    ];
}
