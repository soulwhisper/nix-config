{
  buildPythonPackage,
  fetchurl,
  hatchling,
  aiohttp-retry,
  ...
}:
buildPythonPackage {
  pname = "hindsight-client";
  version = "1.3.1";
  pyproject = true;

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/12/9c/2359afb9dac2b1d3f4afa4d70981b343413ae8cebf337cbf484fc7c6dcef/hindsight_client-1.3.1.tar.gz";
    hash = "sha256-Ph2iPFDdgIGVuBUpKQB/iSCaVgcWyWdtqrHJsrleKMk=";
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
