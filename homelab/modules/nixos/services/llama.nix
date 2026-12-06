# Disabled: services/basalt.nix serves the same two models on the same port (2001).
# The configuration below is the whole of it, kept for reference: uncomment every line to bring it
# back (and take port 2001 from basalt first). The `llama-cpp` flake input is still in flake.nix.
{ pkgs, llama-cpp, ... }:
{
# { pkgs, llama-cpp, ... }:
# let
#     webuiConfig = pkgs.writeText "webui-config.json" (builtins.toJSON {
#         mcpServers = [{
#             name = "searxng";
#             url = "http://192.168.1.11:2002";
#             useProxy = true;
#             enabled = true;
#         }];
#     });
# in
# {
#     services.llama-cpp = {
#         enable = true;
#         package = llama-cpp.packages.${pkgs.stdenv.hostPlatform.system}.cuda;
# 
#         settings = {
#             device = "CUDA0";
#             flash-attn = "on";
#             fit = "on";
# 
#             host = "0.0.0.0";
#             port = 2001;
#             threads = 8;
# 
#             jinja = true;
# 
#             webui-config-file = "${webuiConfig}";
# 
#             models-max = 1;
#             sleep-idle-seconds = 3600;
#             models-preset = (pkgs.formats.ini { }).generate "models-preset.ini" {
#                 "*" = {
#                     dedup-cache-models = true;
#                     parallel = 1;
#                 };
#                 "Qwen4-35B-A3B" = {
#                     hf-repo = "unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL";
# 
#                     no-mmproj = true;
#                     moe-cache-mib = 4928;
#                     moe-cache-cpu-share = 0;
# 
#                     cache-type-k = "q8_0";
#                     cache-type-v = "q4_0";
#                     ctx-size = 196608;
#                     parallel = 2;
# 
#                     temperature = 1.0;
#                     top-p = 0.95;
#                     top-k = 20;
#                     min-p = 0.0;
#                     presence-penalty = 0.0;
#                     repeat-penalty = 1.0;
#                 };
#                 "qwen3.8-flash-next" = {
#                     hf-repo = "unsloth/Qwen3.8-Flash-Next-GGUF:UD-IQ3_XXS";
# 
#                     no-mmproj = true;
# 
#                     moe-cache-mib = 3072;
#                     cache-type-k = "q4_0";
#                     cache-type-v = "q4_0";
#                     ctx-size = 131072;
# 
#                     temperature = 1.0;
#                     top-p = 0.95;
#                     top-k = 20;
#                     min-p = 0.0;
#                     presence-penalty = 0.0;
#                     repeat-penalty = 1.0;
#                 };
#                 "qwen3.8-27B" = {
#                     hf-repo = "unsloth/Qwen3.8-27B-GGUF:UD-Q2_K_XL";
# 
#                     cache-type-k = "q4_0";
#                     cache-type-v = "q4_0";
# 
#                     no-mmproj = true;
# 
#                     ctx-size = 65536;
# 
#                     temperature = 1.0;
#                     top-p = 0.95;
#                     top-k = 20;
#                     min-p = 0.0;
#                     presence-penalty = 0.0;
#                     repeat-penalty = 1.0;
#                 };
#             };
#         };
#     };
# 
#     environment.systemPackages = [
#         llama-cpp.packages.${pkgs.stdenv.hostPlatform.system}.cuda
#             pkgs.python3Packages.huggingface-hub
#     ];
# }
}
