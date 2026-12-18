{pkgs, ...}: {
  home.stateVersion = "26.11";

  # build123d, Loupe, OrcaSlicer MCP and ComfyUI MCP, with their skills.
  modules.programs.ai.integrations.print3d = {
    enable = true;
    organic.enable = true;
  };

  # Every harness the ai profile ships.
  programs = {
    claude-code.enable = true;
    codex.enable = true;
    pi.coding-agent.enable = true;
    github-copilot-cli.enable = true;
    antigravity-cli.enable = true;
    git.enable = true;
  };

  modules.programs.opencode = {
    enable = true;
    default = "v2";
  };

  home.packages = with pkgs; [
    gh
    jq
  ];
}
