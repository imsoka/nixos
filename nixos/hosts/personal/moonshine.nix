{ pkgs, moonshine, ... }:

let
  # Steam es de una sola instancia: con el Steam del escritorio abierto, el
  # steam:// de la sesión se le reenvía y el juego sale en el monitor del PC
  # en vez de en el stream. Se cierra antes de empezar (lo recomienda
  # Moonshine en TIPS.md); el de la sesión usa la misma cuenta, así que
  # logros y Steam Cloud funcionan igual. Si no está abierto no se llama a
  # steam -shutdown, que lo arrancaría.
  closeDesktopSteam = pkgs.writeShellScript "close-desktop-steam" ''
    PATH=${pkgs.lib.makeBinPath [ pkgs.procps pkgs.coreutils ]}
    pgrep -f 'ubuntu12_32/steam' >/dev/null || exit 0
    /run/current-system/sw/bin/steam -shutdown >/dev/null 2>&1 &
    for _ in $(seq 1 30); do
      pgrep -f 'ubuntu12_32/steam' >/dev/null || exit 0
      sleep 1
    done
  '';

  # Lo mismo con Heroic: el heroic://launch del stream se le pasaría al
  # Heroic del escritorio. No tiene un -shutdown como Steam; su proceso
  # principal (Electron con app.asar y sin --type=, que llevan sus procesos
  # hijos) se cierra de forma ordenada con SIGTERM.
  closeDesktopHeroic = pkgs.writeShellScript "close-desktop-heroic" ''
    PATH=${pkgs.lib.makeBinPath [ pkgs.procps pkgs.coreutils pkgs.gnugrep ]}
    heroic_main() {
      for pid in $(pgrep -u "$(id -u)" -f 'heroic-unwrapped-.*app\.asar'); do
        tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q -- '--type=' ||
          echo "$pid"
      done
    }
    pids=$(heroic_main)
    [ -n "$pids" ] || exit 0
    kill $pids 2>/dev/null
    for _ in $(seq 1 15); do
      [ -n "$(heroic_main)" ] || exit 0
      sleep 1
    done
  '';

  # Carátula de Pegasus en Moonlight (portada vertical 600x900) con el logo
  # oficial del proyecto
  pegasusLogo = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/mmatyas/pegasus-frontend/becf2e8b835abd876c0fa0c6274bc13acf71027e/etc/branding/logo.svg";
    hash = "sha256-qhuGdX9atojqgNb+OJhdMBbrc6poLP6Nr14ArcbQSHE=";
  };
  pegasusBoxart = pkgs.runCommand "pegasus-boxart.png" {
    nativeBuildInputs = [ pkgs.imagemagick pkgs.librsvg ];
  } ''
    fonts=${pkgs.dejavu_fonts}/share/fonts/truetype
    rsvg-convert -w 380 -h 380 ${pegasusLogo} -o logo.png
    magick -size 600x900 gradient:'#f4f4f6-#d9d9de' \
      logo.png -gravity center -geometry +0-90 -composite \
      -font $fonts/DejaVuSans-Bold.ttf -fill '#1d1d22' -pointsize 88 \
      -annotate +0+190 'Pegasus' \
      -fill '#ff4b4b' -draw 'rectangle 240,700 360,705' \
      -font $fonts/DejaVuSans.ttf -fill '#55555e' -pointsize 28 \
      -annotate +0+300 'Steam · Epic · GOG · Amazon' \
      $out
  '';

  # Carátula del Escritorio: logo y fondo oficiales de Noctalia
  escritorioBoxart = pkgs.runCommand "escritorio-boxart.png" {
    nativeBuildInputs = [ pkgs.imagemagick pkgs.librsvg ];
  } ''
    assets=${pkgs.noctalia}/share/noctalia/assets
    fonts=${pkgs.dejavu_fonts}/share/fonts/truetype
    rsvg-convert -w 340 -h 340 $assets/noctalia.svg -o logo.png
    magick $assets/noctalia-wallpaper.png -crop 1240x1860+2600+150 +repage \
      -resize 600x900 \
      logo.png -gravity center -geometry +0-110 -composite \
      -font $fonts/DejaVuSans-Bold.ttf -fill '#fff59b' -pointsize 80 \
      -annotate +0+170 'Escritorio' \
      -fill '#fff59b' -draw 'rectangle 250,698 350,702' \
      -font $fonts/DejaVuSans.ttf -fill '#a9aefe' -pointsize 30 \
      -annotate +0+300 'niri · Noctalia' \
      $out
  '';

  # Escritorio completo: niri anidado en el compositor de Moonshine (como
  # cliente Wayland, así toma la resolución del stream) con la misma
  # config.kdl, que arranca Noctalia. Sin login, el gestor systemd de usuario
  # no tiene ~/.nix-profile en el PATH y niri no encontraría noctalia.
  # Tampoco SSH_AUTH_SOCK (startAgent lo exporta en el shell de login), y sin
  # él KeePassXC no puede añadir claves al agente.
  #
  # Moonshine lanza las apps en el gestor systemd del usuario, fuera de toda
  # sesión de logind: polkit no acepta ahí el agente de Noctalia y pkexec no
  # tiene a quién pedir la contraseña. machinectl shell abre una sesión real
  # (PAM login + pam_systemd); polkit la usa como sesión "display" de soka
  # para los procesos sin sesión, así que el agente y pkexec coinciden.
  # El entorno de Moonshine (WAYLAND_DISPLAY, PULSE_SERVER…) pasa por fichero.
  # En ~/.cache y no en $XDG_RUNTIME_DIR: desde moonshine 0.22 el sandbox
  # monta un tmpfs privado ahí, y machinectl (en el host) no vería el fichero.
  noctaliaDesktop = pkgs.writeShellScript "noctalia-desktop" ''
    env=$HOME/.cache/moonshine-desktop.env
    unset INVOCATION_ID SYSTEMD_EXEC_PID MANAGERPID MANAGERPIDFDID \
      MEMORY_PRESSURE_WATCH MEMORY_PRESSURE_WRITE
    mkdir -p "$HOME/.cache"
    (umask 077; export -p > "$env")
    # La app tiene stdin en /dev/null y, con el EOF, machinectl cerraría la sesión
    exec /run/current-system/sw/bin/machinectl shell -q soka@.host \
      ${desktopSession} "$env" < <(exec sleep infinity)
  '';
  # El plugin mpvpaper de Noctalia mata y relanza mpvpaper con pkill -f, que
  # alcanza también al del PC: las dos Noctalia se reiniciaban el vídeo la una
  # a la otra. La del stream ve un ~/.local/state propio (enlaces al real) con
  # noctalia/mpvpaper vacío: sin asignaciones no toca mpvpaper y deja el
  # fondo estático que ya tiene en settings.toml.
  # shortcut: lo que las apps creen en la raíz de ese XDG_STATE_HOME se pierde
  # al cerrar el stream; cambiarlo si el plugin aprende a aislar sesiones.
  streamNoctalia = pkgs.writeShellScriptBin "noctalia" ''
    export XDG_STATE_HOME=$XDG_RUNTIME_DIR/moonshine-state
    exec /home/soka/.nix-profile/bin/noctalia "$@"
  '';
  desktopSession = pkgs.writeShellScript "moonshine-desktop-session" ''
    sid=$XDG_SESSION_ID
    . "$1"
    export XDG_SESSION_ID=$sid XDG_SESSION_TYPE=wayland
    state=$XDG_RUNTIME_DIR/moonshine-state
    rm -rf "$state"
    mkdir -p "$state/noctalia/mpvpaper"
    for f in "$HOME"/.local/state/* "$HOME"/.local/state/.[!.]*; do
      [ -e "$f" ] && [ "''${f##*/}" != noctalia ] && ln -s "$f" "$state/"
    done
    for f in "$HOME"/.local/state/noctalia/*; do
      [ "''${f##*/}" != mpvpaper ] && ln -s "$f" "$state/noctalia/"
    done
    export PATH=${streamNoctalia}/bin:/home/soka/.nix-profile/bin:$PATH
    export SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent
    exec /run/current-system/sw/bin/niri -- ${unlockKeyring}
  '';

  # Sin login, PAM no desbloquea el llavero y las apps (Claude Desktop) no
  # pueden guardar su sesión. Lo pide al entrar: el diálogo de gcr-prompter
  # sale en el stream porque se le pasa el WAYLAND_DISPLAY del niri anidado.
  unlockKeyringPy = pkgs.writeText "unlock-keyring.py" ''
    import gi
    gi.require_version("Secret", "1")
    from gi.repository import Secret
    service = Secret.Service.get_sync(Secret.ServiceFlags.LOAD_COLLECTIONS, None)
    locked = [c for c in service.get_collections() if c.get_locked()]
    if locked:
        service.unlock_sync(locked, None)
  '';
  unlockKeyring = pkgs.writeShellScript "unlock-keyring" ''
    ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd WAYLAND_DISPLAY
    GI_TYPELIB_PATH=${pkgs.libsecret}/lib/girepository-1.0 \
      exec ${pkgs.python3.withPackages (p: [ p.pygobject3 ])}/bin/python3 ${unlockKeyringPy}
  '';
in
{
  # Si arranca antes de que enp4s0 tenga IP, el mDNS no se une al grupo
  # multicast y Moonlight no encuentra el PC en la LAN
  systemd.services.moonshine = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };

  # Sin login, Pegasus corre en la sesión de linger, que logind no da por
  # activa: polkit pediría contraseña para apagar y Pegasus no puede darla.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "soka" && [
            "org.freedesktop.login1.power-off",
            "org.freedesktop.login1.reboot",
            "org.freedesktop.login1.suspend"
          ].indexOf(action.id) >= 0) {
        return polkit.Result.YES;
      }
      // La sesión de logind del Escritorio (ver noctaliaDesktop): solo como
      // soka y solo ese script, así que no da más permisos de los que tiene.
      if (subject.user == "soka" &&
          action.id == "org.freedesktop.machine1.host-shell" &&
          action.lookup("user") == "soka" &&
          action.lookup("program") == "${desktopSession}") {
        return polkit.Result.YES;
      }
    });
  '';

  services.moonshine = {
    enable = true;
    user = "soka";
    uid = 1000;

    # nixpkgs exporta AWS_LC_SYS_USE_SYSTEM=1 a todos los crates Rust, y
    # aws-lc-sys 0.43 aborta si no encuentra una AWS-LC instalada. Se
    # desactiva solo para moonshine, que compila aws-lc desde las fuentes.
    package = moonshine.packages.${pkgs.stdenv.hostPlatform.system}.moonshine.overrideAttrs {
      dontCargoUseSystemLibs = true;
    };

    # Abre los puertos en el firewall local (LAN). No redirigirlos en el router.
    openFirewall = true;

    settings = {
      # Nombre con el que aparece el PC en Moonlight
      name = "Sokix";

      application = [
        {
          # Biblioteca de Steam y Heroic generada por pegasus-library. Pasa
          # por el wrapper de home-manager, que sincroniza antes de abrir
          title = "Pegasus";
          boxart = "${pegasusBoxart}";
          command = [ "/home/soka/.nix-profile/bin/pegasus-fe" ];
          pre_command = [
            [ "${closeDesktopSteam}" ]
            [ "${closeDesktopHeroic}" ]
          ];
        }
        {
          title = "Escritorio";
          boxart = "${escritorioBoxart}";
          command = [ "${noctaliaDesktop}" ];
        }
      ];
    };
  };
}
