{
  lib,
  python3Packages,
  fetchFromGitHub,
  ...
}:

# Derivation for https://github.com/jacob-bd/gemini-notebook-mcp-cli
let
  version = "0.16.10";

  # Remove this and the "pythonPackages" prefix once https://github.com/NixOS/nixpkgs/pull/563493 lands on nixpkgs unstable. We are now building this derivation using unstable
  pythonPackages = python3Packages.overrideScope (
    final: prev: {
      mcp = final.mcp_1;
    }
  );
in

pythonPackages.buildPythonApplication {
  pname = "notebooklm-mcp-cli";
  inherit version;
  pyproject = true;

  src = fetchFromGitHub {
    owner = "jacob-bd";
    repo = "gemini-notebook-mcp-cli";
    rev = "v${version}";
    hash = "sha256-7lXdxnEvC1sE/PGZu6clnspYVLGDWDtPR4oRZ7nLEHE=";
  };

  build-system = with pythonPackages; [
    hatchling
  ];

  dependencies = (
    with pythonPackages;
    [
      httpx
      pydantic
      typer
      rich
      websocket-client
      platformdirs
      pyyaml
      typing-extensions
      filelock
      questionary
      tomlkit
      fastmcp
    ]
  );

  pythonImportsCheck = [
    "notebooklm_tools"
  ];

  meta = {
    description = "Unified CLI and MCP server for Google NotebookLM";
    homepage = "https://github.com/jacob-bd/gemini-notebook-mcp-cli";
    license = lib.licenses.mit;
    mainProgram = "nlm";
  };
}
