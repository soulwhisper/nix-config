{
  buildPythonPackage,
  fetchurl,
  hatchling,
  aiohttp-retry,
  ...
}:
buildPythonPackage {
  pname = "hindsight-client";
  version = "1.3.2";
  pyproject = true;

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/19/6c/1a1faf9a95739da69e52b2cff08120e763c42cc0aad7a78ff2cd09907443/hindsight_client-1.3.2.tar.gz";
    hash = "sha256-r3F9vIV/RyWvGBvbuViZOAPzKMcsItFI80bMcfnOczs=";
  };

  build-system = [ hatchling ];

  # Everything but aiohttp-retry (aiohttp, pydantic, dateutil, typing-extensions,
  # urllib3, yarl, six) is already in hermes' sealed venv; redeclaring it trips
  # the plugin/core collision gate in extraPythonPackages.
  dependencies = [ aiohttp-retry ];

  dontCheckRuntimeDeps = true;
  doCheck = false;

  meta = {
    description = "Python client for Hindsight long-term memory";
    homepage = "https://github.com/vectorize-io/hindsight";
  };
}
