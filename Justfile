# use zshell for shell commands
set shell := ["zsh", "-c"]

# Report deadnix and statix findings without editing (`just fmt` fixes what it can)
lint PATH='.':
  nix shell nixpkgs#deadnix nixpkgs#statix -c sh -c 'deadnix --fail -- {{PATH}} && statix check {{PATH}}'

# Format the nix files in this repo
fmt PATH='.' *ARGS:
  nix fmt {{PATH}} {{ARGS}}
