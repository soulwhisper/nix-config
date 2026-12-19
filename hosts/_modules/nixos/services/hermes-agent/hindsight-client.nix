{
  buildPythonPackage,
  fetchurl,
  hatchling,
  aiohttp-retry,
  ...
}:
buildPythonPackage {
  pname = "hindsight-client";
  version = "1.3.3";
  pyproject = true;

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/58/90/18d43cc5a3cc840ce89538950430e6a70aa88089718349d3454028f8f280/hindsight_client-1.3.3.tar.gz";
    hash = "sha256-jr6OLlLt/KStxvHzc7kD9USIFEr2I7l69er60NlMtxE=";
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
