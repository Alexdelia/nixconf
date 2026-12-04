{ final, ... }:
final.python3Packages.buildPythonApplication {
  pname = "gap-progress";
  version = "0.1.0";
  pyproject = true;

  src = final.lib.fileset.toSource {
    root = ./.;
    fileset = final.lib.fileset.unions [
      ./pyproject.toml
      ./gap_progress
    ];
  };

  build-system = [ final.python3Packages.setuptools ];

  nativeCheckInputs = [ final.python3Packages.pytestCheckHook ];

  meta.mainProgram = "gap-progress";
}
