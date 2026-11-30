# The Eolent packages (until they are on nuget.org)

These `.nupkg` files are what `build/pack-eolent.sh` builds from the pinned commit of eolent-dotnet (`build/eolent-dotnet-ref.txt`). They are committed so that a restore needs neither a clone nor a build of it. When the packages are on nuget.org this folder, `build/pack-eolent.sh` and the pin are removed and the application restores from nuget.org.

To replace them after changing the pin: `build/pack-eolent.sh`, then `cp .cache/feed/*.nupkg build/eolent-feed/` (the symbol packages stay out).

**Licence.** These are builds of Eolent, which is Apache-2.0: every package says so in its own metadata (`<license type="expression">Apache-2.0</license>`), and the licence text is `LICENSE` at the root of this repository. Nothing in the folder is from another project.
