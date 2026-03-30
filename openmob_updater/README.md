# openmob-updater

Helper binary used by OpenMob Hub to apply package updates after the Hub exits.

Supported flows:

- Windows: run the packaged Inno Setup installer silently, then relaunch Hub
- Linux: swap the managed AppImage atomically, then relaunch Hub
