# SPDX-License-Identifier: MIT
{
  projectRootFile = "flake.nix";

  programs = {
    shfmt.enable = true;
    # null makes shfmt read .editorconfig instead of forcing two spaces.
    shfmt.indent_size = null;
    clang-format.enable = true;
    nixfmt.enable = true;
    mdformat = {
      enable = true;
      plugins = _ps: [ _ps.mdformat-gfm ];
      settings.wrap = "no";
    };
  };

  settings.formatter.mdformat.options = [ "--compact-tables" ];

  settings.global.excludes = [
    "tf-a/upstream/**"
    "tf-a/fork/**"
    "hekate/upstream/**"
    "*.patch"
    "*.png"
    "*.xml"
    "LICENSE"
    "*/NOTICE"
    ".gitmodules"
  ];
}
