{
  buildPythonPackage,
  fetchurl,
  hatchling,
  aiohttp-retry,
  ...
}:
buildPythonPackage {
  pname = "hindsight-client";
  version = "1.3.0";
  pyproject = true;

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/2d/9c/952432e88d250e7d99b7a2bf756119932925a45defc0bbd2f2ba93aeb3ba/hindsight_client-1.3.0.tar.gz";
    hash = "sha256-5YiN2dzI1IqmJT2a/x/JtH9Lhd3wADwkpR8Nqz0ixvw=";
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
