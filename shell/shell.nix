# nix-shell environment for testing this Neovim config.
#
# Enter with (from the repo root):
#   nix-shell shell/shell.nix
#
# Provides: neovim (>= 0.10, for vim.islist), make, stylua, luac (lua 5.1),
# git, curl, wget, coreutils.
#
# mini.nvim is NOT fetched from the network: the local checkout at
# /home/tangerineDream/.bookmarks/shared-projects/interim-/mini.nvim is
# exported as MINI_NVIM_RTP so scripts/minimal_init.lua can add it to the
# runtimepath.
{
  pkgs ? import <nixpkgs> { },
}:

pkgs.mkShell {
  packages = with pkgs; [
    neovim # 0.11.x in current channel, satisfies the >= 0.10 requirement
    gnumake
    stylua
    lua5_1 # provides `luac` for syntax checks
    git
    curl
    wget
    coreutils
  ];

  env = {
    MINI_NVIM_RTP = "/home/tangerineDream/.bookmarks/shared-projects/interim-/mini.nvim";
  };

  shellHook = ''
    echo "=== NeoVim_config test shell ==="
    echo "nvim:   $(nvim --version | head -1)"
    echo "make:   $(make --version | head -1)"
    echo "stylua: $(stylua --version)"
    echo "luac:   $(luac -v 2>&1)"
    echo "mini.nvim rtp: ''${MINI_NVIM_RTP:-<unset>}"
    if [ -d "''${MINI_NVIM_RTP}" ]; then
      echo "mini.nvim checkout: FOUND"
    else
      echo "mini.nvim checkout: MISSING (tests will fail to load mini.test)"
    fi
    echo "================================"
  '';
}
