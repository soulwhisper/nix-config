{
  buildPythonPackage,
  fetchurl,
  hatchling,
  aiohttp-retry,
  ...
}:
buildPythonPackage {
  pname = "hindsight-client";
  version = "1.4.1";
  pyproject = true;

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/ec/02/c5085b2899c7e78f295b5c176e32a9117289d4f7de06065790062b82a99a/hindsight_client-1.4.1.tar.gz";
    hash = "sha256-fL6mAeUPI4PkbcOEC1RJw7GzzOlGDMP6IyrpHfOpQ80=";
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
