{ pkgs, ... }:

{
  imports =
    [
      ../../applications/base-programs.nix
      ../../applications/gaming-programs.nix
    ];
  base-programs.enable = true;
  gaming-programs.enable = true;

  programs.thunar = {
    enable = true;
    plugins = with pkgs; [ kdePackages.ark ];
  };

  environment.systemPackages = with pkgs; [
    python3 #codex depends on it
    qbittorrent
  ];
  
  #Work
  nixpkgs.config = { allowUnfree = true; };
}
