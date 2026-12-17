(function () {
  try {
    var pref = null;
    try {
      var raw = window.localStorage.getItem('bloc_signals_hydrate_ThemeCubit');
      if (raw) {
        var parsed = JSON.parse(raw);
        if (parsed && (parsed.preference === 'light' || parsed.preference === 'dark')) {
          pref = parsed.preference;
        }
      }
    } catch (_) {}
    var resolved = pref || (
      window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches
        ? 'light'
        : 'dark'
    );
    document.documentElement.dataset.theme = resolved;
    document.documentElement.style.colorScheme = resolved;
  } catch (_) {}
})();
