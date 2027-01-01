# AutumnBoard

Jailed iOS Theme manager using idevice

## Features
- Supports jailbreak themes (from .deb file) or a folder of icons
- iOS 17+ supported
- No jailbreak or TrollStore required
- Easy to use theme installing and updating

## Public Beta
AutumnBoard is currently released in a public beta state. Expect there to be bugs. If you encounter a bug, open an issue.

## Installing
Download the latest IPA from releases and install it with your favourite signer. If you install in LiveContainer, make sure to enable the LiveContainer mode in settings. An AltSource will be available once there is a stable release.

## App Exceptions
For any apps that have their own URL scheme, AutumnBoard will create app clips using their own URL scheme to make launching faster. However, if an app does not work this way, go into the Manage Exceptions area in settings and add the app as an exception. Adding an exception will make it launch through AutumnBoard like apps that do not have a URL scheme. Any system apps contain automatic exceptions.

## Where do I get themes?
You can import any theme for a jailbroken device from a .deb file, or find many theme zip files on [Havoc Repo](https://havoc.app/search?category=Themes&sort=Popular).

## Building
Download the latest IDevice.xcframework from [here](https://github.com/jkcoxson/idevice/actions), import it to the AutumnBoard/Frameworks directory (create it), and then build the Xcode project normally.

## Acknowledgements
- [Stossy11](https://github.com/Stossy11) - Development assistance and moral support
- [jkcoxson](https://github.com/jkcoxson) - idevice
- [Spidy123222](https://github.com/Spidy123222) - Development assistance
- [LiveContainer](https://github.com/LiveContainer/LiveContainer) - Profile installation
- Transistor - App Icon
