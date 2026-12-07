{
  pkgs,
  pkgsStable,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    vim
    git
    stow
    stackit-cli
    fzf
    zoxide
    starship
    eza
    yazi
    file
    ffmpeg
    _7zz
    poppler-utils
    fd
    ripgrep
    jq
    resvg
    imagemagick
    kubectl
    kubernetes-helm
    kustomize
    pkgsStable.azure-cli
    go
    just
    pkgsStable.direnv
    terraform
    zellij
    neovim
    lua51Packages.luarocks
    (writeShellScriptBin "lua5.1" ''exec ${lua5_1}/bin/lua "$@"'')
    ghostscript
    tectonic
    (symlinkJoin {
      name = "mermaid-cli";
      paths = [ mermaid-cli ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/mmdc" \
          --set PUPPETEER_EXECUTABLE_PATH "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
      '';
    })
    lua-language-server
    typescript-language-server
    vscode-langservers-extracted
    tree-sitter
    stylua
    prettier
    (ruby.withPackages (rubyPackages: [
      rubyPackages."erb-formatter"
      rubyPackages.rubocop
      rubyPackages.solargraph
    ]))
    lazygit
    nodejs
    bat
    gnumake
    zsh-autosuggestions
    zsh-fast-syntax-highlighting
    fastfetch
    cowsay
    cloudfoundry-cli
    docker
    docker-buildx
    colima
    lua

    # Applications
    # macOS 27 reports pid -1 for the wrapped source build, breaking Accessibility clients.
    kitty-bin
    cyberduck
    obsidian
    utm
    vscode
    chatgpt
    spotify-player
    # keepassxc
    # spotify
  ];

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    nerd-fonts._0xproto
    nerd-fonts.agave
    font-awesome
  ];
}
