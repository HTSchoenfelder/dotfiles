{ pkgs, lib, ... }:
{
  # programs.hyprland already supplies matching Hyprland/GTK portal packages,
  # D-Bus integration, dconf support and the graphical session target.
  xdg.portal.xdgOpenUsePortal = true;
  xdg.portal.config.hyprland = {
    default = [
      "hyprland"
      "gtk"
    ];
    "org.freedesktop.impl.portal.FileChooser" = "gtk";
    "org.freedesktop.impl.portal.Settings" = "gtk";
    "org.freedesktop.impl.portal.ScreenCast" = "hyprland";
    "org.freedesktop.impl.portal.Screenshot" = "hyprland";
    "org.freedesktop.impl.portal.GlobalShortcuts" = "hyprland";
    "org.freedesktop.impl.portal.InputCapture" = "hyprland";
    "org.freedesktop.impl.portal.Secret" = "gnome-keyring";
  };

  # The NixOS module supplies both qt5ct and qt6ct and their plugin search paths.
  qt = {
    enable = true;
    platformTheme = "qt5ct";
  };

  nixpkgs.overlays = [
    (_final: prev: {
      insync = prev.insync.override {
        # The inner Debian package contains split debug data that autoPatchelf tries to patch.
        stdenvNoCC = prev.addAttrsToDerivation {
          preFixup = ''
            rm -f "$out/lib/insync/PySide2/Qt/libexec/QtWebEngineProcess.debug"
          '';
        } prev.stdenvNoCC;
      };
    })
  ];

  environment.systemPackages = with pkgs; [
    hyprpolkitagent
    qt6.qtwayland
    adwaita-icon-theme
    insync
    insync-nautilus
  ];

  # Let standalone Nautilus load the Python extension and discover the Insync plugin.
  environment.sessionVariables.NAUTILUS_4_EXTENSION_DIR =
    "${pkgs.nautilus-python}/lib/nautilus/extensions-4";
  environment.pathsToLink = [ "/share/nautilus-python/extensions" ];

  # Reuse upstream units and let the graphical session own their lifetime.
  systemd.packages = with pkgs; [
    dunst
    hyprpolkitagent
  ];
  services.dbus.packages = with pkgs; [
    dunst
    hyprpolkitagent
  ];
  systemd.user.services.dunst = {
    wantedBy = [ "graphical-session.target" ];
    # Notification actions use the session's Rofi and xdg-open commands.
    enableDefaultPath = false;
  };
  systemd.user.services.hyprpolkitagent.wantedBy = [ "graphical-session.target" ];

  # GTK and the Settings portal read GSettings/dconf, including libadwaita's
  # color preference. Keep these as defaults so deliberate user overrides work.
  programs.dconf.profiles.user.databases = [
    {
      settings."org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
        gtk-theme = "Adwaita-dark";
        icon-theme = "Adwaita";
        font-name = "Agave Nerd Font 12";
        monospace-font-name = "Agave Nerd Font 12";
        cursor-theme = "catppuccin-mocha-mauve-cursors";
        cursor-size = lib.gvariant.mkInt32 28;
      };
    }
  ];
}
