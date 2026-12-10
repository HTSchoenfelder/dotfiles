{
  config,
  lib,
  pkgs,
  ...
}:
let
  graphicalSessionService = description: command: {
    inherit description;
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    unitConfig.ConditionEnvironment = "WAYLAND_DISPLAY";
    serviceConfig = {
      Type = "exec";
      ExecStart = command;
      Restart = "on-failure";
      RestartSec = 2;
      Slice = "session.slice";
    };
  };

  hyprlandSessionService = description: command: {
    inherit description;
    wantedBy = [ "hyprland-session.target" ];
    partOf = [ "hyprland-session.target" ];
    after = [ "hyprland-session.target" ];
    serviceConfig = {
      Type = "exec";
      ExecStart = command;
      Restart = "on-failure";
      RestartSec = 2;
      Slice = "session.slice";
    };
  };

  # Clipse's Wayland listener launches these two watchers and exits. Supervise
  # the watchers directly so their lifetime and failures remain visible.
  clipboardService =
    mimeType:
    (graphicalSessionService "Clipse clipboard listener (${mimeType})" "${pkgs.wl-clipboard}/bin/wl-paste --type ${mimeType} --watch ${pkgs.clipse}/bin/clipse -wl-store")
    // {
      path = [
        pkgs.wl-clipboard
        pkgs.bash
        pkgs.which
        config.programs.hyprland.package
      ];
    };

  disabledAutostart = ''
    [Desktop Entry]
    Hidden=true
  '';
in
{
  programs.waybar.enable = true;
  programs.nm-applet.enable = true;

  systemd.user.services = {
    # These GUI tools launch user-configured programs. Keep the session PATH
    # exported by Hyprland instead of replacing it with a minimal daemon PATH.
    waybar = {
      enableDefaultPath = false;
      wantedBy = lib.mkForce [ "hyprland-session.target" ];
      partOf = [ "hyprland-session.target" ];
      after = [ "hyprland-session.target" ];
      # The upstream unit uses a bare kill command; resolve it declaratively.
      serviceConfig.ExecReload = [
        ""
        "${pkgs.coreutils}/bin/kill -SIGUSR2 $MAINPID"
      ];
    };
    nm-applet.enableDefaultPath = false;

    # services.blueman already installs the D-Bus service and upstream unit.
    blueman-applet = {
      enableDefaultPath = false;
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Restart = "on-failure";
        RestartSec = 2;
        Slice = "session.slice";
      };
    };

    udiskie =
      (graphicalSessionService "Removable media automounter" "${pkgs.udiskie}/bin/udiskie --tray")
      // {
        enableDefaultPath = false;
      };
    insync =
      (graphicalSessionService "Insync cloud synchronization" "${pkgs.insync}/bin/insync start --no-daemon")
      // {
        enableDefaultPath = false;
      };
    kp-realtimesync =
      lib.recursiveUpdate
        (graphicalSessionService "KeePass RealTimeSync watcher" "${pkgs.freefilesync}/bin/RealTimeSync %h/kp/kp.ffs_real")
        {
          enableDefaultPath = false;
          after = [
            "graphical-session.target"
            "ssh-agent.service"
          ];
          wants = [ "ssh-agent.service" ];
          environment.SSH_AUTH_SOCK = "%t/ssh-agent";
          unitConfig.ConditionPathExists = "%h/kp/kp.ffs_real";
        };
    hyprpaper = hyprlandSessionService "Hyprland wallpaper daemon" "${pkgs.hyprpaper}/bin/hyprpaper";
    hypridle = hyprlandSessionService "Hyprland idle daemon" "${pkgs.hypridle}/bin/hypridle";
    clipse-text = clipboardService "text";
    clipse-images = clipboardService "image/png";
  };

  # Suppress the XDG autostart entries for managed user services.
  environment.etc = {
    "xdg/autostart/blueman.desktop".text = disabledAutostart;
    "xdg/autostart/insync.desktop".text = disabledAutostart;
    "xdg/autostart/nm-applet.desktop".text = disabledAutostart;
  };
}
