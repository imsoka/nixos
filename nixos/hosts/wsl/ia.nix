# IA local en WSL: ollama con CUDA sobre la GPU de Windows (RTX 2000 Ada, 8 GB).
# opencode (home-manager, soka-wsl) se conecta a http://localhost:11434.
# Los modelos se bajan a mano (`ollama pull <modelo>`), no se declaran aquí.
{ pkgs, ... }:

{
  # Expone el driver de Windows (/usr/lib/wsl/lib: libcuda, libnvidia-ml…) en
  # /run/opengl-driver/lib, donde lo buscan los programas de Nix con CUDA.
  wsl.useWindowsDriver = true;

  services.ollama = {
    enable = true;
    # Solo la arquitectura de esta GPU (Ada = sm_89): compilar para todas tarda horas.
    package = pkgs.ollama-cuda.override { cudaArches = [ "sm_89" ]; };
    # opencode manda prompts largos (system prompt + herramientas): con el contexto
    # por defecto (4k) ollama los recorta y el modelo no ve las herramientas.
    environmentVariables.OLLAMA_CONTEXT_LENGTH = "32768";
  };
}
