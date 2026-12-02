local applications = {
  {
    key = "j",
    name = "Terminal session",
    bundleID = "net.kovidgoyal.kitty",
    sessionKind = "terminal",
    description = "Open terminal session",
  },
  {
    key = "k",
    name = "Development session",
    bundleID = "net.kovidgoyal.kitty",
    sessionKind = "project",
    description = "Open last development project",
  },
  {
    key = "c",
    name = "Code",
    bundleID = "com.microsoft.VSCode",
    newWindowShortcut = {modifiers = {"cmd", "shift"}, key = "n"},
  },
  {
    key = "l",
    name = "Google Chrome",
    bundleID = "com.google.Chrome",
    newWindowShortcut = {modifiers = {"cmd"}, key = "n"},
  },
  {
    id = "chat",
    name = "Google Chat",
    bundleID = "com.google.Chrome.app.pommaclcbfghclhalboakcipcmmndhcj",
  },
  {
    id = "meet",
    name = "Google Meet",
    bundleID = "com.google.Chrome.app.kjgfgldnnfoeklkmfkjfagphfepbbdan",
  },
  {
    id = "gmail",
    name = "Gmail",
    bundleID = "com.google.Chrome.app.fmgjjmmmlfnkbppncabfkddbjimcfncm",
  },
  {
    id = "calendar",
    name = "Google Calendar",
    bundleID = "com.google.Chrome.app.kjbdgfilnfhdoflbpgamdcdgpehopbep",
  },
  {key = ";", name = "Obsidian", bundleID = "md.obsidian"},
  {key = "o", name = "KeePassXC", bundleID = "org.keepassxc.keepassxc"},
  {id = "spotify", name = "Spotify",
    bundleID = "com.google.Chrome.app.pjibgclleladliembfgfagdaldikeohf"},
}

applications.groups = {
  {key = "i", name = "Chat / Meet", applications = {"chat", "meet"}},
  {key = "u", name = "Mail / Calendar", applications = {"gmail", "calendar"}},
}

return applications
