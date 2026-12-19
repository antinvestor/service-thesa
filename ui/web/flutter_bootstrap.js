{{flutter_js}}
{{flutter_build_config}}

// The hosting once told browsers to keep main.dart.js for a year without
// asking again. The new address frees browsers that still hold an old copy.
// It is needed once: the file is now checked for changes on every visit.
for (const build of _flutter.buildConfig.builds) {
  if (build.mainJsPath) build.mainJsPath += "?v=2";
}

_flutter.loader.load();
