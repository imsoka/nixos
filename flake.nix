{
  description = "A very basic flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    moonshine = {
      url = "github:hgaiser/moonshine";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # NixOS dentro de WSL2 (host sokix-wsl)
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, moonshine, nixos-wsl }:
  let
    system = "x86_64-linux";
    
    pkgs = import nixpkgs {
      inherit system;
      
      config = {
        allowUnfree = true;
      };
    };

  in
  {

  # Entorno para compilar Longshot (https://git.magicbean.dev/MagicBeanDev/Longshot)
  # desde sus fuentes: `nix develop ~/.config/nixos#longshot`, y dentro
  # `python -I nx2/make_game.py --nup <juego.nup> --out ~/Games/Longshot`.
  # No es una derivación porque la compilación parte de la copia del juego del usuario.
  devShells.${system}.longshot =
    let
      llvm = pkgs.llvmPackages_23;
      # clang con lld envuelto: el build enlaza con -fuse-ld=lld y necesita el
      # dynamic linker y los rpath de Nix
      stdenv = pkgs.overrideCC llvm.stdenv (llvm.clang.override { bintools = llvm.bintools; });
    in
    (pkgs.mkShell.override { inherit stdenv; }) {
      packages = with pkgs; [
        pkg-config
        ffmpeg-headless
        sdl2-compat
        vulkan-loader
        # shortcut: faltan astc-encoder-py y texture2ddecoder en nixpkgs; sin
        # ellos el juego usa los iconos de botones de Switch
        (python3.withPackages (p: with p; [
          lz4 numpy capstone unicorn zstandard fonttools pillow archspec
        ]))
      ];
      LONGSHOT_VULKAN_HEADERS = "${pkgs.vulkan-headers}/include";
      LONGSHOT_SPIRV_HEADERS = "${pkgs.spirv-headers}/include";
      LONGSHOT_VMA_HEADERS = "${pkgs.vulkan-memory-allocator}/include";
    };

  nixosConfigurations = {
    sokix = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit system moonshine; };

      modules = [
        moonshine.nixosModules.default
        ./nixos/hosts/personal/configuration.nix
      ];
    };

    sokix-work = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit system; };

      modules = [
        ./nixos/hosts/work/configuration.nix
      ];
    };

    # Portátil del trabajo con Windows: NixOS dentro de WSL2
    sokix-wsl = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit system; };

      modules = [
        nixos-wsl.nixosModules.default
        ./nixos/hosts/wsl/configuration.nix
      ];
    };
  };

  };
}
