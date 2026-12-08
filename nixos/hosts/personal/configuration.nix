# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./boot.nix
      ./locale.nix
      ./applications.nix
      ./gpu.nix
      ./moonshine.nix
      ./tailscale.nix
      ./graphical-environment.nix
      ./sound.nix
      ./hardware-configuration.nix
    ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  #Enable networking
  networking.hostName = "sokix"; # Define your hostname.
  networking.networkmanager.enable = true;
  networking.interfaces.enp4s0.wakeOnLan.enable = true; # WoL (paquete mágico) desde LAN e internet

  #Define gamer group
  users.groups.gamer = {};  

  programs.ssh.startAgent = true;

  # Claude Desktop descarga su propio binario de Claude Code (no es de Nix);
  # nix-ld le da el cargador dinámico en /lib64.
  programs.nix-ld.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.soka = {
    isNormalUser = true;
    description = "Victor Araque Casaus";
    extraGroups = [ "networkmanager" "wheel" "gamer" "docker" "gamemode" "input" "uinput" "moonshine" ];
  };

  #Quitar cuando Lutris deje de depender de gtk2
  nixpkgs.config.problems.handlers."gtk+".broken = "warn";
  
  services.gnome.gnome-keyring.enable = true;
  services.gnome.gcr-ssh-agent.enable = false;
  security.pam.services.greetd.enableGnomeKeyring = true;
 
  services.blueman.enable = true;
  services.gvfs.enable = true;

  # El botón de apagado no hace nada (pulsación corta ni larga)
  services.logind.settings.Login = {
    HandlePowerKey = "ignore";
    HandlePowerKeyLongPress = "ignore";
  };
  services.tumbler.enable = true;

  nixpkgs.config.permittedInsecurePackages = [
    "electron-27.3.11"
  ];
  nixpkgs.config.allowBroken = true;

  system.stateVersion = "23.11";
}
